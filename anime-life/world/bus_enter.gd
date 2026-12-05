extends Node3D
# One parked city bus at the Main-Street-side stop that the player can board, walk in and sit in. Hotaru bus interior v1 (bus_enter.glb + data/bus_enter.json).
# Doors open only when the player taps Board / Get off, then shut again. Boarding and getting off are short scripted walks (the floor is 0.9 m above the road,
# more than the 0.5 m step-up), sitting is a short move to the seat's eye point. While scripted or seated the player's own physics is off (player.ctl).
# The traffic bus (bus_city + LODs) is untouched.
const GLB := "res://assets/models/vehicles/bus_enter.glb"
const FLOOR_Y := 0.9
const REACH_SEAT := 1.15
const REACH_DOOR := 1.0
const OUT_REACH := 1.8
const BOARD_T := 1.6
const ALIGHT_T := 1.4
const SIT_T := 0.8
var d: Dictionary
var ap: AnimationPlayer
var hull: Array = []
var inside_shapes: Array = []
var state := "out"      # out, boarding, in, seated, alight
var st := 0.0
var path: Array = []    # global points for a scripted walk
var yaw_from := 0.0
var yaw_to := 0.0
var seat_i := -2        # -1 = driver, >= 0 index in d.seats
var rider: CharacterBody3D = null   # the player sitting in a seat, pinned after physics so a moving bus cannot leave them behind
var cool := 0.0
var close_in := -1.0
var sit_from := Vector3.ZERO
var sit_to := Vector3.ZERO
var sit_loc := Vector3.ZERO   # the seat's eye point in bus space: the eye follows the bus while it drives
var last_by := 0.0
# Driving (the parked bus is the only one you can drive; the traffic buses are untouched). Kinematic: no physics, a shape test stops it at walls.
# Suspension look: the body leans and pitches with the road under its wheels and settles after a bump. Small and
# tunable on purpose - a bus that jitters looks broken, so this follows the bump profile, it does not shake.
const LEAN_GAIN := 7.0          # how much of the road's own slope the body takes (1 = the body sits on the road)
const LEAN_MAX := 0.16          # radians, about 9 degrees: first version deliberately obvious, tune down after he confirms
const LEAN_STIFF := 22.0        # spring pulling the body back to level
const LEAN_DAMP := 6.2          # damping: settles in about half a second without ringing
# The eye is not rolled and not heaved with the body on purpose: first person, a camera that rolls makes him sick.
# He sees the shell lean around him, the horizon stays level, which is how a bus feels.
const MAX_V := 11.0
const MAX_REV := 3.0
const ACC := 2.8
const BRAKE := 6.0
const COAST := 1.5
const MAX_STEER := 0.5          # lock at top speed
const MAX_STEER_LOW := 0.8      # lock when slow: the phone report said the bus barely turned (yaw rate was only 0.4 rad/s at 4 m/s)
const STEER_RATE := 3.2
const WHEELBASE := 5.5
const STILL_V := 0.3
var speed := 0.0
var hud: CanvasLayer = null   # ui/driving.gd: ignition, pedals, wheel, horn, lights
var has_gauge := false      # cars have a fuel gauge, the bus does not
var fuel := 100.0
var fx: Node = null           # world/vehicle_fx.gd: lamps and sounds for this vehicle
var steer := 0.0
var cab: Node3D
var hull_box := AABB()
var own_rids: Array = []
var qshape: BoxShape3D
var body: Node3D = null       # the visible bus, hung on a pivot so the shell can lean without moving the collision
var lean := 0.0               # current body roll (rad)
var lean_v := 0.0
var pitch := 0.0
var pitch_v := 0.0

func build(pos: Vector3, yaw_deg: float) -> void:
	position = pos; rotation_degrees.y = yaw_deg
	d = JSON.parse_string(FileAccess.get_file_as_string("res://data/bus_enter.json"))
	body = Node3D.new(); body.name = "Body"; add_child(body)
	var inst: Node3D = (load(GLB) as PackedScene).instantiate(); body.add_child(inst)
	var far: float = float(Quality.cfg().draw_dist)
	for g in inst.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = minf(110.0, far); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cab = load("res://world/cab_props.gd").add(self, "bus", Vector3(-0.62, 1.585, -4.44), Vector3(0, 0.417, 0.909), 30.0)
	if cab != null and body != null:   # the wheel and the dash lean with the shell they sit in
		var co: Transform3D = cab.transform
		cab.get_parent().remove_child(cab); body.add_child(cab); cab.transform = co
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty(): ap = aps[0]
	var hb := StaticBody3D.new(); hb.name = "HullBody"; add_child(hb)
	for b in d.city_bus_hull.boxes: hull.append(_box(hb, b.center, b.size))
	var ib := StaticBody3D.new(); ib.name = "InteriorBody"; add_child(ib)
	for b in d.city_bus_interior.boxes: inside_shapes.append(_box(ib, b.center, b.size))
	# a closed door leaf in each door gap (same height as the wall, width from door_zones), so nobody walks out sideways; Get off is the only way out
	for z in d.door_zones: inside_shapes.append(_box(ib, [z.center[0], 1.9, z.center[2]], [0.1, 2.0, z.width]))
	_set_inside(false)
	# shape used to test the bus against the world: the hull's outline lifted above curbs (0.55 m), a little smaller than the hull
	var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
	for b in d.city_bus_hull.boxes:
		var c := Vector3(b.center[0], b.center[1], b.center[2]); var h := Vector3(b.size[0], b.size[1], b.size[2]) * 0.5
		lo = lo.min(c - h); hi = hi.max(c + h)
	hull_box = AABB(lo, hi - lo)
	fx = load("res://world/vehicle_fx.gd").new(); fx.name = "Fx"; add_child(fx); fx.setup("bus_enter", "bus")
	qshape = BoxShape3D.new(); qshape.size = Vector3(hull_box.size.x - 0.15, 1.6, hull_box.size.z - 0.15)
	own_rids = [hb.get_rid(), ib.get_rid()]

func _box(body: StaticBody3D, c: Array, s: Array) -> CollisionShape3D:
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(s[0], s[1], s[2]); cs.shape = bs
	cs.position = Vector3(c[0], c[1], c[2]); body.add_child(cs); return cs

func _set_inside(on: bool) -> void:
	for c in hull: c.set_deferred("disabled", on)
	for c in inside_shapes: c.set_deferred("disabled", not on)

func _doors(open: bool) -> void:
	if ap == null or not ap.has_animation("doors_open"): return
	if open: ap.play("doors_open", -1, 1.0, false)
	else: ap.play("doors_open", -1, -1.0, true)

func _process(_dt: float) -> void:
	if state != "seated" or rider == null or not is_instance_valid(rider) or st < SIT_T: return
	var net = _net()
	if net != null:
		var drv: int = net.ride_driver(name)
		if drv != 0 and drv != multiplayer.get_unique_id() and net.cars.has(name):
			var cs: Array = net.cars[name]
			global_position = global_position.lerp(cs[0], 0.6)
			rotation.y = lerp_angle(rotation.y, cs[1], 0.6)
	sit_to = to_global(sit_loc)
	rider.cam.global_position = sit_to
	rider.global_position = sit_to - Vector3(0, rider.EYE, 0)
	rider.velocity = Vector3.ZERO

func _net() -> Node:
	var n := get_tree().root.find_child("NetPlay", true, false)
	return n if n != null and n.on else null

func _yaw() -> float:
	return deg_to_rad(rotation_degrees.y)

func door_world(i: int) -> Vector3:
	var c: Array = d.door_zones[i].center
	return to_global(Vector3(c[0], 0.0, c[2]))

func _nearest_door(p: Vector3) -> int:
	var best := -1; var bd := 1e9
	for i in d.door_zones.size():
		var dw := door_world(i); var dd := Vector2(p.x - dw.x, p.z - dw.z).length()
		if dd < bd: bd = dd; best = i
	return best

func _seat_pos(i: int) -> Array:
	if i < 0: return [d.driver.position, d.driver.eye]
	return [d.seats[i].position, d.seats[i].eye]

# main.gd calls this every physics frame. true = the bus owns the button this frame.
# A passenger standing in the aisle is carried by the bus's own motion, whatever moved it: with a friend driving the
# bus moves through the network path, and a body left standing in the saloon stays in world space and falls out.
# The delta is measured against the transform at the previous frame, so a move made outside this tick counts too.
var _carry_xf := Transform3D()
var _carry_init := false
func tick(pl: CharacterBody3D, t: Node, dt: float) -> bool:
	var owned := _tick_body(pl, t, dt)
	if state == "in" and pl != null and is_instance_valid(pl) and _carry_init:
		var np: Vector3 = global_transform * (_carry_xf.affine_inverse() * pl.global_position)
		var d: Vector3 = np - pl.global_position
		if d.length_squared() > 0.000000001: pl.carry(d)
		var dy: float = wrapf(rotation.y - _carry_xf.basis.get_euler().y, -PI, PI)
		if absf(dy) > 0.000001: pl.yaw += dy
	_carry_xf = global_transform
	_carry_init = true
	return owned

func _tick_body(pl: CharacterBody3D, t: Node, dt: float) -> bool:
	visible = pl.get_parent().district.visible
	cool = maxf(0.0, cool - dt)
	var net = _net()
	if net != null:
		var drv: int = net.ride_driver(name)
		if drv != 0 and drv != multiplayer.get_unique_id() and net.cars.has(name):
			# a friend drives the bus: follow their transform, our passengers ride along because the seats are bus-local
			var cs: Array = net.cars[name]
			global_position = global_position.lerp(cs[0], 0.5)
			rotation.y = lerp_angle(rotation.y, cs[1], 0.5)
		elif state == "seated" and seat_i == -1:
			net.send_car(name, global_position, _yaw())   # we drive: tell the others where the bus is
	if close_in > 0.0:
		close_in -= dt
		if close_in <= 0.0: _doors(false); close_in = -1.0
	if state != "in": t.obtn2.visible = false
	match state:
		"out":
			if not visible: return false
			var p := pl.global_position
			if absf(p.y - 0.35) > 1.2: return false
			var i := _nearest_door(p); var dw := door_world(i)
			if Vector2(p.x - dw.x, p.z - dw.z).length() < OUT_REACH:
				t.show_open("Board bus")
				if t.take_open() and cool <= 0.0: _start_board(pl, i)
				return true
			return false
		"boarding", "alight":
			t.hide_open(); t._open = false
			_advance(pl, dt); return true
		"in":
			var lp := to_local(pl.global_position)
			var di := _nearest_door(pl.global_position)
			var dc: Array = d.door_zones[di].center
			var near_door: bool = Vector2(lp.x - dc[0], lp.z - dc[2]).length() < REACH_DOOR
			var ns := _near_seat(lp)   # [seat, other seat of the same pair or -2]
			var si: int = ns[0]
			if near_door:
				t.show_open("Get off"); t.obtn2.visible = false
				if t.take_open() and cool <= 0.0: _start_alight(pl, di)
			elif si != -2:
				var oth: int = ns[1]
				if si == -1:
					t.show_open("Sit (driver)"); t.obtn2.visible = false
				elif oth != -2:
					# a seat pair: the near one is the aisle seat, the far one the window seat
					var a_i := si if absf(float(d.seats[si].position[0])) < absf(float(d.seats[oth].position[0])) else oth
					var w_i := oth if a_i == si else si
					t.show_open("Sit (aisle)"); t.show_open2("Sit (window)")
					if t.take_open() and cool <= 0.0: _start_sit(pl, a_i)
					elif t.take_open2() and cool <= 0.0: _start_sit(pl, w_i)
					return true
				else:
					t.show_open("Sit"); t.obtn2.visible = false
				if t.take_open() and cool <= 0.0: _start_sit(pl, si)
			else:
				t.hide_open(); t._open = false; t._open2 = false
			return true
		"seated":
			if st < SIT_T:
				st += dt; _sit_move(pl)
				t.hide_open(); t._open = false
				return true
			if seat_i == -1:
				_drive(pl, t, dt)
				if absf(speed) > STILL_V:
					t.hide_open(); t._open = false
					t.hint.text = ("Hold the key to start, then gas and steer" if hud != null else "Drive: stick up / down, left / right")
					return true
				t.hint.text = ("Hold the key to start, then gas and steer" if hud != null else "Drive: stick up / down, left / right")
			else:
				_sit_move(pl)
			t.show_open("Stand up")
			if t.take_open() and cool <= 0.0: t.hint.text = ""; _stand(pl)
			return true
	return false

func _near_seat(lp: Vector3) -> Array:
	if lp.y < FLOOR_Y - 0.4 or lp.y > FLOOR_Y + 0.6: return [-2, -2]
	var dp: Array = d.driver.position
	# the driver's seat sits behind the cab screen; from the aisle in front of the first row it is the target
	if lp.z < -2.45 and Vector2(lp.x - dp[0], lp.z - dp[2]).length() <= 1.4: return [-1, -2]
	var best := -2; var bd := REACH_SEAT
	for i in d.seats.size():
		var sp: Array = d.seats[i].position
		var e := Vector2(lp.x - sp[0], lp.z - sp[2]).length()
		if e < bd: bd = e; best = i
	if best == -2: return [-2, -2]
	var oth := -2
	for i in d.seats.size():
		if i != best and d.seats[i].side == d.seats[best].side and absf(float(d.seats[i].position[2]) - float(d.seats[best].position[2])) < 0.05:
			var sp2: Array = d.seats[i].position
			if Vector2(lp.x - sp2[0], lp.z - sp2[2]).length() < REACH_SEAT + 0.2: oth = i
	return [best, oth]

func _lock(pl: CharacterBody3D, on: bool) -> void:
	pl.ctl = on
	pl.velocity = Vector3.ZERO; pl._h = Vector2.ZERO

func _start_board(pl: CharacterBody3D, di: int) -> void:
	var c: Array = d.door_zones[di].center
	var p0 := pl.global_position
	# out on the kerb, onto the first step, then into the aisle just inside the door
	path = [p0, to_global(Vector3(c[0] + 1.1, 0.35, c[2])), to_global(Vector3(c[0], FLOOR_Y, c[2])), to_global(Vector3(0.45, FLOOR_Y, c[2]))]
	_start_walk(pl, "boarding", BOARD_T, _yaw())
	_doors(true); close_in = BOARD_T + 0.6
	_set_inside(true)

func _start_alight(pl: CharacterBody3D, di: int) -> void:
	rider = null
	var c: Array = d.door_zones[di].center
	var p0 := pl.global_position
	path = [p0, to_global(Vector3(c[0], FLOOR_Y, c[2])), to_global(Vector3(c[0] + 1.1, 0.35, c[2])), to_global(Vector3(c[0] + 1.6, 0.35, c[2]))]
	_start_walk(pl, "alight", ALIGHT_T, _yaw() - PI / 2.0)   # turn to face the road side the door opens to
	_doors(true); close_in = ALIGHT_T + 0.6

func _start_walk(pl: CharacterBody3D, s: String, dur: float, yaw: float) -> void:
	_lock(pl, true); state = s; st = 0.0; yaw_from = pl.yaw; yaw_to = yaw_from + wrapf(yaw - yaw_from, -PI, PI); cool = 0.5

func _advance(pl: CharacterBody3D, dt: float) -> void:
	st += dt
	var dur := BOARD_T if state == "boarding" else ALIGHT_T
	var k := clampf(st / dur, 0.0, 1.0)
	var ks := k * k * (3.0 - 2.0 * k)
	var seg := ks * float(path.size() - 1)
	var i := mini(int(seg), path.size() - 2)
	var p: Vector3 = (path[i] as Vector3).lerp(path[i + 1], seg - float(i))
	pl.global_position = p
	pl.yaw = lerp_angle(yaw_from, yaw_to, ks)
	pl.cam.global_position = p + Vector3(0, pl.EYE, 0)
	if k >= 1.0:
		if state == "boarding":
			state = "in"; _lock(pl, false)
			pl.teleport(path[path.size() - 1] + Vector3(0, 0.05, 0))
		else:
			state = "out"; _lock(pl, false); _set_inside(false)
			pl.teleport(path[path.size() - 1] + Vector3(0, 0.1, 0))
		cool = 0.5

func _start_sit(pl: CharacterBody3D, si: int) -> void:
	var n0 = _net()
	if si == -1 and n0 != null and n0.ride_driver(name) not in [0, multiplayer.get_unique_id()]:
		return   # a friend is already driving: the cab is theirs, sit as a passenger instead
	seat_i = si; st = 0.0; cool = 0.5; rider = pl
	var sp: Array = _seat_pos(si)
	sit_from = pl.cam.global_position
	sit_loc = Vector3(sp[1][0], sp[1][1], sp[1][2]); last_by = _yaw(); speed = 0.0; steer = 0.0
	sit_to = to_global(sit_loc)
	yaw_from = pl.yaw; yaw_to = yaw_from + wrapf(_yaw() - yaw_from, -PI, PI)
	_lock(pl, true); state = "seated"
	close_in = -1.0
	var net = _net()
	if net != null: net.claim_ride(name, 0 if si == -1 else si + 1)   # seat 0 is the driver, passengers follow after
	if si == -1 and hud != null: _hud_on(true)

func _sit_move(pl: CharacterBody3D) -> void:
	var k := clampf(st / SIT_T, 0.0, 1.0); var ks := k * k * (3.0 - 2.0 * k)
	sit_to = to_global(sit_loc)
	var eye := sit_from.lerp(sit_to, ks)
	pl.cam.global_position = eye
	pl.global_position = eye - Vector3(0, pl.EYE, 0)
	if st < SIT_T: pl.yaw = lerp_angle(yaw_from, yaw_to, ks)

func _stand(pl: CharacterBody3D) -> void:
	var sp: Array = _seat_pos(seat_i)
	# back into the aisle level with the seat (the driver stands just behind the cab screen)
	var spot := Vector3(0.0, FLOOR_Y + 0.05, sp[0][2]) if seat_i >= 0 else Vector3(0.0, FLOOR_Y + 0.05, -2.55)
	speed = 0.0; steer = 0.0
	if hud != null and hud.active: _hud_on(false)
	var net = _net()
	if net != null: net.leave_ride(name)
	rider = null
	state = "in"; _lock(pl, false); pl.teleport(to_global(spot)); cool = 0.5

func _hud_on(on: bool) -> void:
	hud.set_active(on, has_gauge)
	if fx != null: fx.lamps_update(hud)
	if on:
		for sg in ["engine_start_requested", "engine_stop_requested", "horn_pressed", "toggled"]:
			var cb := Callable(self, "_on_" + sg)
			if not hud.is_connected(sg, cb): hud.connect(sg, cb)
	elif fx != null: fx.engine(false); fx.lamps_update(hud)

func _on_engine_start_requested() -> void:
	if hud.active and not hud.engine_on and (not has_gauge or fuel > 0.0):
		hud.set_engine(true)
		if fx != null: fx.engine(true)

func _on_engine_stop_requested() -> void:
	hud.set_engine(false)
	if fx != null: fx.engine(false)

func _on_horn_pressed() -> void:
	if fx != null: fx.horn()

func _on_toggled(_w: String) -> void:
	if fx != null: fx.lamps_update(hud)

func _free_at(xf: Transform3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = qshape
	var c := hull_box.get_center()
	q.transform = xf * Transform3D(Basis.IDENTITY, Vector3(c.x, 0.55 + 0.8, c.z))
	q.exclude = own_rids + [get_parent().player.get_rid()]
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# Driving the parked bus from the driver's seat: stick up = gas, down = brake then reverse, left / right = steer. Stops at walls and buildings.
func _drive(pl: CharacterBody3D, t: Node, dt: float) -> void:
	if st < SIT_T:
		st += dt; _sit_move(pl); return
	var v := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if t.move.length() > 0.1: v = t.move
	v = v.limit_length(1.0)
	var thr := -v.y
	var brk := false
	if hud != null:
		# with the HUD the stick is gone: the engine must be on, gas and brake are buttons, steering is the wheel or the arrows
		hud.vehicle_speed = speed
		if fx != null: fx.update(hud, speed, dt)
		if not hud.engine_on: v = Vector2.ZERO; thr = 0.0
		else:
			v = Vector2(hud.steer, 0.0); thr = hud.gas
			brk = hud.brake > 0.5
			if has_gauge and fuel <= 0.0: thr = 0.0; _on_engine_stop_requested()
	if brk:
		if speed > 0.05: thr = 0.0; speed = move_toward(speed, 0.0, BRAKE * dt)   # braking
		else: thr = -1.0                                                          # held while stopped: reverse
	if absf(thr) < 0.1:
		speed = move_toward(speed, 0.0, COAST * dt)
	elif thr * speed < 0.0:
		speed = move_toward(speed, 0.0, BRAKE * dt)   # pushing against the way it rolls: brake first
	else:
		var tgt := thr * (MAX_V if thr > 0.0 else MAX_REV)
		speed = move_toward(speed, tgt, ACC * dt) if absf(tgt) > absf(speed) else move_toward(speed, tgt, BRAKE * dt)
	var lock := lerpf(MAX_STEER_LOW, MAX_STEER, clampf(absf(speed) / MAX_V, 0.0, 1.0))
	steer = move_toward(steer, v.x * lock, STEER_RATE * dt)
	load("res://world/cab_props.gd").turn(cab, steer, 4.0)
	if absf(speed) > 0.01:
		var xf := global_transform
		var dy := -(speed / WHEELBASE) * tan(steer) * dt
		var nxf := Transform3D(Basis(Vector3.UP, dy) * xf.basis, xf.origin + (-xf.basis.z) * speed * dt)
		if _free_at(nxf) or not _free_at(xf):
			global_transform = nxf
		else:
			speed = 0.0
	var sbm = get_tree().root.find_child("SpeedBumps", true, false)   # speed bumps (world/speed_bumps.gd): slow down and ride the profile
	if sbm != null:
		if not has_meta("by"): set_meta("by", global_position.y)
		speed = sbm.vehicle_step(self, speed, dt, float(get_meta("by")), 1.0)
	_body_lean(dt)
	var by := _yaw()
	pl.yaw += wrapf(by - last_by, -PI, PI); last_by = by
	_sit_move(pl)

# The body follows the road: sample the bump height under the front and rear axles for pitch and under the two wheel
# lines for roll, then let a damped spring carry the body there. Scaled by the bump height, so a rumble strip gives a
# shiver and a hump gives one clear lean and a settle, and flat road gives nothing at all.
func _body_lean(dt: float) -> void:
	if body == null: return
	var sbm = get_tree().root.find_child("SpeedBumps", true, false)
	var roll_t := 0.0
	var pitch_t := 0.0
	if sbm != null and absf(speed) > 0.4:
		var b := global_transform.basis
		var f: Vector3 = b * Vector3(0, 0, -1)
		var r: Vector3 = b * Vector3(1, 0, 0)
		var o: Vector3 = global_position
		var hl: float = sbm.height_at_world(o - r * 1.05)
		var hr: float = sbm.height_at_world(o + r * 1.05)
		var hf: float = sbm.height_at_world(o + f * 1.60)
		var hb: float = sbm.height_at_world(o - f * 1.60)
		roll_t = clampf(atan2(hr - hl, 2.10) * LEAN_GAIN, -LEAN_MAX, LEAN_MAX)
		pitch_t = clampf(atan2(hb - hf, 3.20) * LEAN_GAIN, -LEAN_MAX, LEAN_MAX)
	lean_v += (roll_t - lean) * LEAN_STIFF * dt - lean_v * LEAN_DAMP * dt
	lean += lean_v * dt
	pitch_v += (pitch_t - pitch) * LEAN_STIFF * dt - pitch_v * LEAN_DAMP * dt
	pitch += pitch_v * dt
	body.rotation = Vector3(pitch, 0.0, lean)
