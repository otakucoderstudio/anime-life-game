extends Node3D
# One parked Hotaru car_hatch the player can enter (Enter prompt at the door), start with the key, and drive. Same HUD as the bus plus a fuel gauge in percent.
# Kinematic like the bus: no physics, a shape test stops it at walls. Fuel drains by distance and a little at idle; at 0 the engine dies. No refuel yet.
const GLB := "res://assets/models/vehicles/car_hatch_sky_v8_1.glb"
const MAX_V := 16.0
const MAX_REV := 4.0
const ACC := 4.5
const BRAKE := 9.0
const COAST := 2.0
const MAX_STEER := 0.55
const STEER_RATE := 2.2
const WHEELBASE := 2.7
const STILL_V := 0.3
const ENTER_R := 2.8
const SIT_T := 0.6
const EYE := Vector3(0.38, 1.12, -0.15)   # driver (right side, left-hand traffic), car-local
const HIDE_WHEN_DRIVING := ["car_hatch_sky", "car_hatch_coral", "car_hatch_cream", "glass_front", "glass_side_l", "glass_side_r"]
const WHEEL_TILT := 18.0   # degrees, v8 steer_wheel disc normal points back and up
const STEER_RATIO := 4.0
const M_PER_PCT := 50.0
const IDLE_PCT_S := 0.02
var hud: CanvasLayer = null
var fx: Node = null
var state := "out"    # out, entering, driving
const PASS := Vector3(-0.38, 0.5, 0.5)   # passenger seat, car-local (driver sits at x 0.38)
var riding := false   # we are a passenger in a car somebody else drives
var rider: CharacterBody3D = null   # the player sitting in our passenger seat
var st := 0.0
var speed := 0.0
var steer := 0.0
var fuel := 100.0
var _fuel_pct := -1   # last whole percent drawn: the gauge label is a text layout, do not redo it every physics frame
var cool := 0.0
var last_by := 0.0
var sit_from := Vector3.ZERO
var yaw_from := 0.0
var yaw_to := 0.0
var own_rids: Array = []
var qshape: BoxShape3D
var body: StaticBody3D
var cab: Node3D   # v8 steer_wheel node, turns with the steer angle
var mesh: Node3D   # the whole car is one closed mesh: it is hidden while the player sits inside (the camera would see its inner roof and floor)
var far_lod: Node3D = null   # merged proxy for the parked car seen from far away (35 parts = 35 draws for a few pixels)
var _far_on := false
const LOD_FAR := 26.0        # metres; inside this the detailed car with its doors and steering wheel is drawn

func build(pos: Vector3, yaw_deg: float) -> void:
	position = pos; rotation_degrees.y = yaw_deg
	var inst: Node3D = (load(GLB) as PackedScene).instantiate(); add_child(inst); mesh = inst
	var far: float = float(Quality.cfg().draw_dist)
	cab = inst.get_node_or_null("steer")   # Hotaru v8 steering wheel (pivot at the wheel centre, tilt baked into the mesh)
	if cab != null: cab.set_meta("axis", Vector3(0, sin(deg_to_rad(WHEEL_TILT)), cos(deg_to_rad(WHEEL_TILT))))
	for g in inst.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = minf(110.0, far); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body = StaticBody3D.new(); body.name = "Body"; add_child(body)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(1.86, 1.2, 3.89); cs.shape = bs; cs.position = Vector3(0, 0.95, 0); body.add_child(cs)
	own_rids = [body.get_rid()]
	qshape = BoxShape3D.new(); qshape.size = Vector3(1.7, 1.0, 3.7)
	fx = load("res://world/vehicle_fx.gd").new(); fx.name = "Fx"; add_child(fx); fx.setup("car_hatch", "car")
	_build_far_lod()

# Hotaru's car is 35 mesh nodes over 2 materials. Parked and far away that is 35 draw calls for a car a few pixels
# tall, so the far copy is the same geometry merged into one mesh per material (2 draws). The detailed car keeps its
# parts, animations and prompts; the proxy is only shown while the player is out of the car and well away from it.
func _build_far_lod() -> void:
	if mesh == null: return
	var parts := mesh.find_children("*", "MeshInstance3D", true, false)
	if parts.size() < 2: return
	var inv: Transform3D = mesh.global_transform.affine_inverse()
	var tools := {}
	for p in parts:
		var mi := p as MeshInstance3D
		if mi.mesh == null: continue
		for si in mi.mesh.get_surface_count():
			var mt = mi.mesh.surface_get_material(si)
			var key: String = String(mt.resource_name) if mt != null else "none"
			var st = tools.get(key)
			if st == null:
				st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
				if mt != null: st.set_material(mt)
				tools[key] = st
			st.append_from(mi.mesh, si, inv * mi.global_transform)
	var root := Node3D.new(); root.name = "FarLOD"
	var far: float = float(Quality.cfg().draw_dist)
	for key in tools:
		var am: ArrayMesh = tools[key].commit()
		if am == null or am.get_surface_count() == 0: continue
		var out := MeshInstance3D.new(); out.name = "far_" + key
		out.mesh = am; out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.visibility_range_end = minf(110.0, far)
		root.add_child(out)
	if root.get_child_count() == 0: root.queue_free(); return
	root.visible = false
	add_child(root); far_lod = root

func _set_far_lod(on: bool) -> void:
	if far_lod == null or on == _far_on: return
	_far_on = on
	far_lod.visible = on
	if mesh != null: mesh.visible = not on

func _yaw() -> float:
	return rotation.y   # player yaw is radians, the car faces local -Z like the player at yaw 0

func door_world() -> Vector3:
	return to_global(Vector3(1.2, 0, -0.15))

# The passenger is pinned here, after physics, from the car's current transform. Doing it only in tick() let the seat
# outrun them at speed (the transform arrives 10 times a second and the car moves up to 1.6 m between packets).
func _process(_dt: float) -> void:
	if not riding or rider == null or not is_instance_valid(rider): return
	var net = _net()
	if net == null: return
	if net.cars.has(name):
		var cs: Array = net.cars[name]
		global_position = global_position.lerp(cs[0], 0.6)
		rotation.y = lerp_angle(rotation.y, cs[1], 0.6)
	var eye: Vector3 = to_global(PASS) + Vector3(0, 0.62, 0)
	rider.cam.global_position = eye
	rider.global_position = eye - Vector3(0, rider.EYE, 0)
	rider.velocity = Vector3.ZERO
	rider.yaw = _yaw()

func _net() -> Node:
	var n := get_tree().root.find_child("NetPlay", true, false)
	return n if n != null and n.on else null

func _free_at(xf: Transform3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = qshape
	q.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.55 + 0.5, 0))
	q.exclude = own_rids + [get_parent().player.get_rid()]; q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _lock(pl: CharacterBody3D, on: bool) -> void:
	pl.ctl = on; pl.velocity = Vector3.ZERO; pl._h = Vector2.ZERO

func tick(pl: CharacterBody3D, t: Node, dt: float) -> bool:
	visible = pl.get_parent().district.visible
	cool = maxf(0.0, cool - dt)
	# far LOD: only while nobody is in or at the car, so prompts and the open-door animations always see the real mesh
	var away := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()
	_set_far_lod(state == "out" and not riding and away > LOD_FAR)
	var net = _net()
	if net != null:
		var drv: int = net.ride_driver(name)
		if drv != 0 and drv != multiplayer.get_unique_id():
			return _ride_along(pl, t, net)   # a friend drives: we follow their car and can ride in it
		if riding: _stand_up(pl)             # they got out: stand next to the car again
		if state == "driving": net.send_car(name, global_position, _yaw())
	match state:
		"out":
			if not visible: return false
			var p := pl.global_position
			if absf(p.y - 0.35) > 1.2: return false
			var dw := door_world()
			var part := _near_part(p)
			if Vector2(p.x - dw.x, p.z - dw.z).length() < ENTER_R:
				t.show_open("Enter")
				if part != "": t.show_open2(_part_label(part))   # second prompt above Enter: the panel you stand next to
				var ent: bool = t.take_open()
				if ent and cool <= 0.0: _enter(pl)
				elif part != "" and t.take_open2(): _toggle_part(part)
				return true
			if part != "":
				t.show_open(_part_label(part))
				if t.take_open(): _toggle_part(part)
				return true
			return false
		"entering":
			t.hide_open(); t._open = false
			st += dt; _seat_move(pl)
			if st >= SIT_T: state = "driving"; _hud(true)
			return true
		"driving":
			_drive(pl, t, dt)
			if absf(speed) > STILL_V: t.hide_open(); t._open = false
			else:
				t.show_open("Get out")
				if t.take_open() and cool <= 0.0: _exit(pl)
			t.hint.text = "Hold the key to start, then gas and steer" if not hud.engine_on else ""
			return true
	return false

# a friend is driving this car: follow their transform, and either ride in the passenger seat or ask for it at the door
func _ride_along(pl: CharacterBody3D, t: Node, net) -> bool:
	if net.cars.has(name):
		var cs: Array = net.cars[name]
		global_position = global_position.lerp(cs[0], 0.5)
		rotation.y = lerp_angle(rotation.y, cs[1], 0.5)
	var seat: int = net.ride_seat(name, multiplayer.get_unique_id())
	if seat > 0:
		riding = true; rider = pl
		if not pl.ctl: _lock(pl, true)
		var eye: Vector3 = to_global(PASS) + Vector3(0, 0.62, 0)
		pl.cam.global_position = eye
		pl.global_position = eye - Vector3(0, pl.EYE, 0)
		pl.yaw = _yaw()
		t.hide_open(); t._open = false
		t.show_open("Get out")
		if t.take_open():
			net.leave_ride(name); _stand_up(pl)
		return true
	if riding: _stand_up(pl)
	if not visible: return false
	var p := pl.global_position
	if absf(p.y - 0.35) > 1.2: return false
	var dw := door_world()
	if Vector2(p.x - dw.x, p.z - dw.z).length() < ENTER_R:
		t.show_open("اركب")
		if t.take_open(): net.claim_ride(name, 1)
		return true
	return false

func _stand_up(pl: CharacterBody3D) -> void:
	if not riding: return
	riding = false; rider = null
	_lock(pl, false)
	pl.teleport(to_global(Vector3(1.7, 0.1, -0.15)))

# Hotaru v8.1 animations: hood_open, trunk_open, flap_open (1 s each). Stand at the front, rear or the left rear fuel flap to get a prompt; tap to open, tap again to close.
const PARTS := {"hood_open": ["Hood", Vector3(0, 0, -2.3), 1.5], "trunk_open": ["Trunk", Vector3(0, 0, 2.5), 1.5], "flap_open": ["Fuel flap", Vector3(-1.5, 0, 1.5), 1.2]}
var _parts_open := {}

func _near_part(p: Vector3) -> String:
	var lp := to_local(p); var best := ""; var bd := 1e9
	for k in PARTS:
		var d := Vector2(lp.x - PARTS[k][1].x, lp.z - PARTS[k][1].z).length()
		if d < float(PARTS[k][2]) and d < bd: bd = d; best = k
	return best

func _part_label(k: String) -> String:
	return ("Close " if _parts_open.get(k, false) else "Open ") + String(PARTS[k][0])

func _toggle_part(k: String) -> void:
	var ap := mesh.get_node_or_null("AnimationPlayer") as AnimationPlayer if mesh != null else null
	if ap == null or not ap.has_animation(k): return
	if _parts_open.get(k, false): ap.play_backwards(k)
	else: ap.play(k)
	_parts_open[k] = not _parts_open.get(k, false)

func _close_parts() -> void:
	var ap := mesh.get_node_or_null("AnimationPlayer") as AnimationPlayer if mesh != null else null
	if ap == null: return
	for k in _parts_open:
		if _parts_open[k]: ap.play_backwards(k)
		_parts_open[k] = false

func _enter(pl: CharacterBody3D) -> void:
	_close_parts()
	state = "entering"; st = 0.0; cool = 0.5; speed = 0.0; steer = 0.0
	var net = _net()
	if net != null: net.claim_ride(name, 0)
	sit_from = pl.cam.global_position; last_by = _yaw()
	yaw_from = pl.yaw; yaw_to = yaw_from + wrapf(_yaw() - yaw_from, -PI, PI)
	_lock(pl, true)
	if fx != null: fx.door(true)

func _hud(on: bool) -> void:
	# v8 has a real interior (dash, seats, liner) that stays visible from the driver eye. The outer shell and the glass panes are hidden while driving:
	# seen from inside they read as big grey see-through panels and a blue bar across the sky.
	for nm in HIDE_WHEN_DRIVING:
		var hn := mesh.find_child(nm, true, false)
		if hn != null: hn.visible = not on
	hud.set_active(on, true)
	if on:
		_fuel_pct = -1; _show_fuel()
		for sg in ["engine_start_requested", "engine_stop_requested", "horn_pressed", "toggled"]:
			var cb := Callable(self, "_on_" + sg)
			if not hud.is_connected(sg, cb): hud.connect(sg, cb)
	elif fx != null: fx.engine(false)
	if fx != null: fx.lamps_update(hud)

func _show_fuel() -> void:
	# key = whole percent plus the fill-colour band (critical <= 10, low <= 25), so the bar colour still flips exactly at the thresholds
	var pct := int(round(fuel)) * 3 + (2 if fuel <= 10.0 else (1 if fuel <= 25.0 else 0))
	if pct == _fuel_pct: return
	_fuel_pct = pct
	hud.set_fuel(fuel)

func _on_engine_start_requested() -> void:
	if state == "driving" and hud.active and not hud.engine_on and fuel > 0.0:
		hud.set_engine(true); fx.engine(true)

func _on_engine_stop_requested() -> void:
	hud.set_engine(false); fx.engine(false)

func _on_horn_pressed() -> void:
	fx.horn()

func _on_toggled(_w: String) -> void:
	fx.lamps_update(hud)

func _seat_move(pl: CharacterBody3D) -> void:
	var k := clampf(st / SIT_T, 0.0, 1.0); var ks := k * k * (3.0 - 2.0 * k)
	var eye := sit_from.lerp(to_global(EYE), ks)
	pl.cam.global_position = eye; pl.global_position = eye - Vector3(0, pl.EYE, 0)
	if st < SIT_T: pl.yaw = lerp_angle(yaw_from, yaw_to, ks)

func _exit(pl: CharacterBody3D) -> void:
	if hud.engine_on: _on_engine_stop_requested()
	_hud(false)
	speed = 0.0; steer = 0.0
	var spot := to_global(Vector3(1.7, 0.1, -0.15))
	var net = _net()
	if net != null: net.leave_ride(name)
	state = "out"; _lock(pl, false); pl.teleport(spot); cool = 0.6
	fx.door(false)

func _drive(pl: CharacterBody3D, t: Node, dt: float) -> void:
	hud.vehicle_speed = speed
	fx.update(hud, speed, dt)
	var thr := 0.0; var v := 0.0; var brk := false
	if hud.engine_on:
		v = hud.steer; thr = hud.gas; brk = hud.brake > 0.5
		if fuel <= 0.0: thr = 0.0; _on_engine_stop_requested()
		else: fuel = maxf(0.0, fuel - IDLE_PCT_S * dt)
	if brk:
		if speed > 0.05: thr = 0.0; speed = move_toward(speed, 0.0, BRAKE * dt)
		else: thr = -1.0
	if absf(thr) < 0.1:
		speed = move_toward(speed, 0.0, COAST * dt)
	elif thr * speed < 0.0:
		speed = move_toward(speed, 0.0, BRAKE * dt)
	else:
		var tgt := thr * (MAX_V if thr > 0.0 else MAX_REV)
		speed = move_toward(speed, tgt, ACC * dt) if absf(tgt) > absf(speed) else move_toward(speed, tgt, BRAKE * dt)
	steer = move_toward(steer, v * MAX_STEER, STEER_RATE * dt)
	if cab != null: cab.basis = Basis(cab.get_meta("axis"), -steer * STEER_RATIO)
	if absf(speed) > 0.01:
		var xf := global_transform
		var dy := -(speed / WHEELBASE) * tan(steer) * dt
		var nxf := Transform3D(Basis(Vector3.UP, dy) * xf.basis, xf.origin + (-xf.basis.z) * speed * dt)
		if _free_at(nxf) or not _free_at(xf):
			if hud.engine_on and fuel > 0.0: fuel = maxf(0.0, fuel - absf(speed) * dt / M_PER_PCT)
			global_transform = nxf
		else: speed = 0.0
	var sbm = get_tree().root.find_child("SpeedBumps", true, false)   # speed bumps (world/speed_bumps.gd): slow down and ride the profile
	if sbm != null:
		if not has_meta("by"): set_meta("by", global_position.y)
		speed = sbm.vehicle_step(self, speed, dt, float(get_meta("by")), 0.8)
	_show_fuel()
	var by := _yaw()
	pl.yaw += wrapf(by - last_by, -PI, PI); last_by = by
	_seat_move(pl)
