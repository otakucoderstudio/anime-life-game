extends Node3D
# One interior room (Hotaru GLB + collider boxes from colliders.json). Built far from the street at room_org.
# Rules from STREET-SYSTEM / COLLIDERS: origin = floor centre, door on the -Z wall, lighting 0.8 / 0.5 / 0.75.
const FILES := {
	"school_gym": "res://assets/models/interiors_v3/interior_school_gym_v1.glb",
	"school_classroom": "res://assets/models/interiors_v3/interior_school_classroom_v1.glb",
	"school": "res://assets/models/interiors_v3/interior_school_corridor_v1.glb",
	"house_b": "res://assets/models/interiors_v3/interior_house_b_v1.glb",
	"house_a": "res://assets/models/interiors_v3/interior_house_a_v1.glb",
	"apartment_b": "res://assets/models/interiors_v3/interior_apartment_v11.glb",
	"apartment_a": "res://assets/models/interiors_v3/interior_apartment_v11.glb",
	"pharmacy": "res://assets/models/interiors_v3/interior_pharmacy_v11.glb",
	"bakery": "res://assets/models/interiors_v3/interior_bakery_v11.glb",
	"ramen": "res://assets/models/interiors_v3/interior_ramen_v11.glb",
	"home": "res://assets/models/interiors_v3/interior_home_ground_v3.glb",
	"boutique": "res://assets/models/interiors_v3/interior_boutique_v1.glb",
	"cafe": "res://assets/models/interiors_v3/interior_cafe_v32.glb",
	"library": "res://assets/models/interiors_v3/interior_library_v3.glb",
	"metro": "res://assets/models/interiors_v3/interior_metro_station_v3.glb",
	"konbini": "res://assets/models/interiors_v3/interior_konbini_v3.glb",
	"supermarket": "res://assets/models/interiors_v3/interior_supermarket_v1.glb",
	"bookstore": "res://assets/models/interiors_v3/interior_bookstore_v1.glb",
	"barber": "res://assets/models/interiors_v3/interior_barber_v1.glb",
	"phone": "res://assets/models/interiors_v3/interior_phone_v141.glb",
	"clothing": "res://assets/models/interiors_v3/interior_clothing_v1.glb",
	"electronics": "res://assets/models/interiors_v3/interior_electronics_v1.glb",
}
var kind: String
var hx := 3.0
var hz := 3.0
var door_x := 0.0
var stands: Array = []   # phone shop display boxes (islands, counter, cabinets): {id, p: world centre, hx, hz}
var seats: Array = []   # {id, p: world-space seat centre} for every chair, stool, sofa or bench box

func build(k: String, spec: Dictionary, colliders: Dictionary) -> bool:
	kind = k
	hx = spec.hx; hz = spec.hz; door_x = spec.door_x
	if FILES.has(k) or spec.has("glb"):
		var inst: Node3D = load(String(FILES.get(k, spec.get("glb", "")))).instantiate(); add_child(inst)
		if spec.has("glb"): inst.position = Vector3(0, -float(spec.get("glb_y", 0.0)), -float(spec.get("glb_cz", 0.0)))   # informal v3.1: model sits in shell-local coords, shift the floor to y 0 and the room centre to the origin
		var bb := _bounds(inst, inst)
		#v1.1 model closes the wall: patch off
		if k == "home":
			_home_upstairs()
			_ceiling(bb.position.x, bb.end.x, bb.position.z, bb.end.z, 2.55, [[-4.3, -3.3, -1.34, 1.3]], "CeilingGround")
		else:
			_ceiling(bb.position.x, bb.end.x, bb.position.z, bb.end.z, bb.end.y - 0.02, [], "Ceiling")
	else:
		_placeholder(k)
		_ceiling(-hx, hx, -hz, hz, 3.0, [], "Ceiling")
	_solid(Vector3(0, -0.5, 0), Vector3(hx * 2 + 6, 1, hz * 2 + 6))
	# four walls, 3 m high, placed just outside the inner half size
	var wh: float = float(spec.get("wall_h", 3.0))
	_solid(Vector3(0, wh / 2.0, -hz - 0.5), Vector3(hx * 2 + 2, wh, 1))
	_solid(Vector3(0, wh / 2.0, hz + 0.5), Vector3(hx * 2 + 2, wh, 1))
	_solid(Vector3(-hx - 0.5, wh / 2.0, 0), Vector3(1, wh, hz * 2))
	_solid(Vector3(hx + 0.5, wh / 2.0, 0), Vector3(1, wh, hz * 2))
	if spec.has("levels"): _levels(spec)
	if colliders.has(k):
		for b in colliders[k].boxes:
			if String(b.id).ends_with("_pit"): continue  # metro track pit already lies outside the walkable bounds
			# Hotaru v1.1: only chairs and stools (0.40 m boxes) may shrink, to about 0.25 m
			var sx: float = float(b.size[0]); var sz: float = float(b.size[2])
			if sx <= 0.46 and sz <= 0.46 and (kind != "home" or String(b.id).contains("chair")):
				sx = 0.25; sz = 0.25
			var ly := 0.0
			if b.has("lv") and spec.has("levels"): ly = float(spec.levels[int(b.lv)])   # informal v3.1: y is up from the floor of the box's level
			_solid(Vector3(b.center[0], b.center[1] + ly, b.center[2]), Vector3(sx, b.size[1], sz))
			var bid := String(b.id)
			if bid.contains("chair") or bid.contains("stool") or bid.contains("sofa") or bid.contains("couch") or bid.contains("bench") or bid.contains("seat"):
				seats.append({"id": bid, "p": global_position + Vector3(b.center[0], ly, b.center[2])})
	if kind == "phone": _phone_stands()
	var o := OmniLight3D.new(); o.position = Vector3(0, float(spec.get("light_y", 3.4)), 0); o.light_energy = 0.75; o.omni_range = maxf(hx, hz) * 1.7
	if kind == "phone":   # Hotaru lighting advice: warm ceiling lamp light so the taupe walls do not go grey-lilac under the cool ambient
		o.light_color = Color(1.0, 0.88, 0.70); o.light_energy = 1.25; o.omni_range *= 1.3
	add_child(o)
	# The room light is the only shadow caster inside: give it the whole quadrant of the shadow atlas (1 shadow at 2048 px instead of a quarter of that), it removed the stair-stepped shadow edges on walls and doors
	o.shadow_normal_bias = 2.0; o.shadow_bias = 0.05
	var vp := get_viewport()
	if vp != null: vp.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	# interiors follow the Quality button: room-light shadows and ambient level per tier
	var apply := func():
		o.shadow_enabled = Quality.cfg().int_shadows
		var m := get_parent()
		if m != null and m.get("env") != null and m.get("inside_kind") != "":
			m.env.ambient_light_energy = float(Quality.cfg().int_ambient)
	Quality.changed.connect(apply)
	tree_exiting.connect(func(): if Quality.changed.is_connected(apply): Quality.changed.disconnect(apply))
	apply.call()
	return true

# Multi-floor informal kits (Hotaru v3.1): one stairwell column at the back-right. Each upper floor is a slab with a hole over the stairs, and each run is a straight
# walkable ramp (box) from the floor of one level to the floor of the next, along the tread line of the model. spec.levels = floor tops (ground = 0), spec.stair = column.
func _levels(spec: Dictionary) -> void:
	var lv: Array = spec.levels; var st: Dictionary = spec.stair
	var x0: float = st.x0; var x1: float = st.x1; var zb: float = st.zb; var zt: float = st.zt
	for j in range(1, lv.size()):
		var top: float = lv[j]; var cy := top - 0.15
		for r in [[-hx, x0, -hz, hz], [x1, hx, -hz, hz], [x0, x1, -hz, st.hole0], [x0, x1, st.hole1, hz]]:
			if r[1] - r[0] < 0.02 or r[3] - r[2] < 0.02: continue
			_solid(Vector3((r[0] + r[1]) / 2.0, cy, (r[2] + r[3]) / 2.0), Vector3(r[1] - r[0], 0.3, r[3] - r[2]))
		# the run up to this floor
		var y0: float = lv[j - 1]; var rise := top - y0; var run := zt - zb
		var ang := atan2(rise, run); var length := sqrt(rise * rise + run * run)
		var nrm := Vector3(0, cos(ang), -sin(ang))
		var mid := Vector3((x0 + x1) / 2.0, y0 + rise / 2.0, zb + run / 2.0) - nrm * 0.1
		var body := _solid(mid, Vector3(x1 - x0, 0.2, length))
		body.rotation.x = -ang
		var o := OmniLight3D.new(); o.position = Vector3(0, top + 2.4, 0); o.light_energy = 0.7; o.omni_range = maxf(hx, hz) * 1.8; add_child(o)

# Hotaru's school corridor model has an open slot in the north wall between the two windows (x -0.6..0.6, y 0..2.45 at z -8.0): the sky showed through it. A plain wall-coloured
# quad closes it (colour = the average of the neighbouring wall vertex colours). The model itself should be fixed by Hotaru.
func _patch_school_wall() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.BACK)
	var z := -7.995
	var a := Vector3(-0.62, 0.0, z); var b := Vector3(0.62, 0.0, z); var c := Vector3(0.62, 2.45, z); var d := Vector3(-0.62, 2.45, z)
	for v in [a, c, b, a, d, c]: st.add_vertex(v)
	var mi := MeshInstance3D.new(); mi.name = "WallPatch"; mi.mesh = st.commit()
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.72, 0.65, 0.56); mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

# Hotaru interiors come without a ceiling or roof (the sky showed through). One flat plane at the top of the model, one draw call, lit by the room light, seen from below only.
func _bounds(n: Node, root: Node3D) -> AABB:
	var out := AABB(); var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var t := Transform3D.IDENTITY; var p: Node = m
		while p != null and p != root.get_parent():
			if p is Node3D: t = (p as Node3D).transform * t
			p = p.get_parent()
		if p == null: t = m.transform
		var ab: AABB = t * m.get_aabb()
		out = ab if first else out.merge(ab); first = false
	return out

func _ceiling(x0: float, x1: float, z0: float, z1: float, y: float, holes: Array, nm: String) -> Node3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.DOWN)
	var rects: Array = [[x0, x1, z0, z1]]
	for h in holes:
		rects = [[x0, h[0], z0, z1], [h[1], x1, z0, z1], [h[0], h[1], z0, h[2]], [h[0], h[1], h[3], z1]]
	for r in rects:
		if r[1] - r[0] < 0.01 or r[3] - r[2] < 0.01: continue
		var a := Vector3(r[0], y, r[2]); var b := Vector3(r[1], y, r[2]); var c := Vector3(r[1], y, r[3]); var d := Vector3(r[0], y, r[3])
		for v in [a, b, c, a, c, d]: st.add_vertex(v)
	var mi := MeshInstance3D.new(); mi.name = nm; mi.mesh = st.commit()
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.30, 0.28, 0.26); mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	return mi

func _solid(c: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = size; cs.shape = bs; body.add_child(cs); add_child(body); body.position = c
	return body

func spawn_point() -> Vector3:
	return global_position + Vector3(door_x, 0.1, -hz + 0.7)

# Plain labelled box room for buildings whose Hotaru interior has not arrived yet. No furniture, no design.
func _placeholder(k: String) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color(0.78, 0.78, 0.82)
	var x0 := -hx; var x1 := hx; var z0 := -hz; var z1 := hz; var y1 := 3.0
	var v := [Vector3(x0,0,z0), Vector3(x1,0,z0), Vector3(x1,0,z1), Vector3(x0,0,z1), Vector3(x0,y1,z0), Vector3(x1,y1,z0), Vector3(x1,y1,z1), Vector3(x0,y1,z1)]
	# inside faces: floor and 4 walls, wound to face the room
	var faces := [[0,3,2,1], [0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7]]
	for f in faces:
		var a: Vector3 = v[f[0]]; var b: Vector3 = v[f[1]]; var d: Vector3 = v[f[2]]
		st.set_color(c)
		st.set_normal((b - a).cross(d - b).normalized())
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[f[i]])
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m; add_child(mi)
	if Quality.debug_labels():     # never in a release build: see quality.gd debug_labels()
		var l := Label3D.new(); l.text = "PLACEHOLDER\n" + k; l.font_size = 96; l.pixel_size = 0.01
		l.position = Vector3(0, 1.6, hz - 0.05); l.rotation_degrees.y = 180; l.modulate = Color(0.2, 0.2, 0.25)
		add_child(l)

# ---- Home v3: ground floor + upper floor + bedroom, scripted stair climb (Hotaru INTEGRATION.md, home v3) ----
const HOME_UPPER := "res://assets/models/interiors_v3/interior_home_upper_v3.glb"
const HOME_BEDROOM := "res://assets/models/interiors_v3/home_bedroom_large_girl_v3.glb"
const HOME_COLL := "res://docs/hotaru/home-interior/colliders_home_v3.json"
var upper_nodes: Array = []
var upper_bodies: Array = []
var upper_ceiling: Node3D = null
var upstairs := false
var climbing := false
var armed := true
var climb_t := 0.0
var climb_from := Vector3.ZERO
var climb_to := Vector3.ZERO
var climb_up := true

func _home_upstairs() -> void:
	var up: Node3D = load(HOME_UPPER).instantiate(); add_child(up); upper_nodes.append(up)
	var bed: Node3D = load(HOME_BEDROOM).instantiate(); add_child(bed); upper_nodes.append(bed)
	bed.rotation_degrees.y = 90.0; bed.position = Vector3(1.65, 2.84, 0)
	var d = JSON.parse_string(FileAccess.get_file_as_string(HOME_COLL))
	var boxes: Array = []
	for b in d.upper_floor.boxes: boxes.append(b)
	for b in d.upper_floor["bedroom_v3_placed_yaw90_offset_1.65_2.84_0"]: boxes.append(b)
	# floor slab with the stairwell hole x -4.3..-3.3, z -1.34..1.3 (collision only)
	for s in [[-3.3, 4.3, -3.0, 3.0], [-4.3, -3.3, -3.0, -1.34], [-4.3, -3.3, 1.3, 3.0]]:
		boxes.append({"id": "slab", "center": [(s[0] + s[1]) / 2.0, 2.69, (s[2] + s[3]) / 2.0], "size": [s[1] - s[0], 0.3, s[3] - s[2]]})
	for b in boxes:
		var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
		bs.size = Vector3(b.size[0], b.size[1], b.size[2]); cs.shape = bs; body.add_child(cs); add_child(body)
		body.position = Vector3(b.center[0], b.center[1], b.center[2]); upper_bodies.append(body)
	var ub := _bounds(up, up)
	upper_ceiling = _ceiling(ub.position.x, ub.end.x, ub.position.z, ub.end.z, ub.end.y - 0.02, [], "CeilingUpper")
	_set_upstairs(false)

func _set_upstairs(on: bool) -> void:
	upstairs = on
	if upper_ceiling != null: upper_ceiling.visible = on
	var cg := get_node_or_null("CeilingGround")
	if cg != null: cg.visible = not on
	for n in upper_nodes: n.visible = on
	for b in upper_bodies: b.collision_layer = 1 if on else 0

func _physics_process(dt: float) -> void:
	if kind != "home": return
	var m = get_parent()
	if m == null or not ("player" in m): return
	var pl: CharacterBody3D = m.player
	if climbing:
		climb_t += dt
		var k := minf(climb_t / 1.2, 1.0)
		pl.global_position = climb_from.lerp(climb_to, k)
		pl.velocity = Vector3.ZERO
		if pl.cam != null:
			pl.cam.global_position = pl.global_position + Vector3(0, 4.6, 3.6).rotated(Vector3.UP, pl.yaw)
			pl.cam.look_at(pl.global_position + Vector3(0, 1.2, 0))
		if k >= 1.0:
			climbing = false
			_set_upstairs(climb_up)
			var dest := Vector3(-3.8, 2.89, 1.9) if climb_up else Vector3(-3.0, 0.1, -0.8)
			pl.global_position = global_position + dest
			pl.yaw = 0.0 if climb_up else PI
			pl.set_physics_process(true)
		return
	var lp: Vector3 = pl.global_position - global_position
	var da := Vector2(lp.x + 3.0, lp.z + 0.8).length()
	var db := Vector2(lp.x + 3.8, lp.z - 1.9).length()
	if not armed:
		if da > 1.0 and db > 1.0: armed = true
		return
	if not upstairs and lp.y < 1.0 and absf(lp.x + 3.0) < 0.5 and absf(lp.z + 0.8) < 0.5:
		_start_climb(pl, true, Vector3(-3.8, 0.025, -1.2), Vector3(-3.8, 2.84, 1.34))
	elif upstairs and lp.y > 2.0 and absf(lp.x + 3.8) < 0.5 and absf(lp.z - 1.9) < 0.5:
		_start_climb(pl, false, Vector3(-3.8, 2.84, 1.34), Vector3(-3.8, 0.025, -1.2))

func _start_climb(pl: CharacterBody3D, up: bool, a: Vector3, b: Vector3) -> void:
	climbing = true; armed = false; climb_t = 0.0; climb_up = up
	climb_from = global_position + a; climb_to = global_position + b
	pl.set_physics_process(false)
	if up: _set_upstairs(true)

# Hotaru phone shop r1 stands: 20 display stands, one per slot PH01..PH20, slot i shows catalog phone i on its stand. Stand GLB nodes carry their own position (shop-local, same origin as the room).
# stands: {id, idx, p (world), hx, hz} per slot, so the Try prompt at a stand knows which catalog phone it shows.
func _phone_stands() -> void:
	var sg = load("res://assets/models/interiors_v3/phoneshop_stands.glb")
	if sg != null: add_child((sg as PackedScene).instantiate())
	var slots = JSON.parse_string(FileAccess.get_file_as_string("res://data/phone_display_slots.json"))
	var cat = JSON.parse_string(FileAccess.get_file_as_string("res://data/phones_catalog.json"))
	if not (slots is Dictionary and cat is Dictionary): return
	var phones: Array = cat.phones
	var i := 0
	for sl in slots.slots:
		var pos := Vector3(sl.position_glb_godot[0], sl.position_glb_godot[1], sl.position_glb_godot[2])
		stands.append({"id": String(sl.slot_id), "idx": i, "p": global_position + pos, "hx": 0.3, "hz": 0.3})
		if i < phones.size():
			var ps = load(String(phones[i].model))
			if ps != null:
				var ph: Node3D = (ps as PackedScene).instantiate()
				var yaw := deg_to_rad(float(sl.yaw_deg_godot)); var tilt := deg_to_rad(float(sl.tilt_back_deg))
				var bb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -tilt)
				ph.basis = bb
				var half_h := 0.078   # phone models are centred, about 0.155 m tall; origin of the slot is the bottom centre
				ph.position = pos + bb * Vector3(0, half_h, 0.012)
				add_child(ph)
		i += 1
	var col = JSON.parse_string(FileAccess.get_file_as_string("res://data/phoneshop_stand_colliders.json"))
	if col is Dictionary:
		for b in col.boxes:
			var c: Array = b.shop_local.center; var sz: Array = b.shop_local.size
			_solid(Vector3(c[0], c[1], c[2]), Vector3(sz[0], sz[1], sz[2]))
