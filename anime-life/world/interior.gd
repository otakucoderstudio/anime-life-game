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
var door_tex: Texture2D = null   # the street from the door (set by main.gd before build): fills the doorway hole
var _holes: Array = []           # [x0, x1, ytop, z] per opening in the model's own -Z wall (door and windows)
var stands: Array = []   # phone shop display boxes (islands, counter, cabinets): {id, p: world centre, hx, hz}
var seats: Array = []   # {id, p: world-space seat centre} for every chair, stool, sofa or bench box
var solids: Array = []  # {p, s} room-space centre and size of every collision box this room built: world/props.gd places loose objects on them

func build(k: String, spec: Dictionary, colliders: Dictionary) -> bool:
	kind = k
	hx = spec.hx; hz = spec.hz; door_x = spec.door_x
	if FILES.has(k) or spec.has("glb"):
		var inst: Node3D = load(String(FILES.get(k, spec.get("glb", "")))).instantiate(); add_child(inst)
		if spec.has("glb"): inst.position = Vector3(0, -float(spec.get("glb_y", 0.0)), -float(spec.get("glb_cz", 0.0)))   # informal v3.1: model sits in shell-local coords, shift the floor to y 0 and the room centre to the origin
		if door_tex != null: _holes = _find_wall_holes(inst)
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
	# Loose objects on this room's counters (world/props.gd). They spawn asleep, so an untouched room costs nothing;
	# AL_PROPS=0 removes them, which is the fallback if a phone cannot afford them.
	var pr = preload("res://world/props.gd").new(); pr.name = "Props"; add_child(pr); pr.spawn(kind, solids, hx, hz)
	# Light pool decals on the cafe counter and tables (Hotaru POOL_DECALS): seven quads, one draw call. AL_POOLS=0 removes
	# them, which is the fallback if a phone cannot afford the transparency.
	if kind == "cafe":
		var pd = preload("res://world/pool_decals.gd").new(); pd.name = "PoolDecals"; add_child(pd); pd.build()
	# THE TEXTURE PASS HAS TO BE CALLED. It shipped in #450 as a module with nothing calling it, so the room in the build was
	# still the old vertex-coloured shell while the tests rendered the textured one. It runs here, after the shell exists and
	# before the lights, and AL_INTERIOR_TEX=0 turns it off.
	if kind == "cafe":
		var it = preload("res://world/interior_tex.gd").new(); it.name = "InteriorTex"; add_child(it); it.apply(self)
		# The menu board: its own quad with her board texture, 5 mm proud of the wall face. AL_BOARD=0 removes it.
		var bd = preload("res://world/cafe_board.gd").new(); bd.name = "BoardFace"; add_child(bd); bd.build()
	var o := OmniLight3D.new(); o.position = Vector3(0, float(spec.get("light_y", 3.4)), 0); o.light_energy = 0.75; o.omni_range = maxf(hx, hz) * 1.7
	# CAFE LIGHTING, first pass. The room had one omni at 0.75 energy doing all of it, which is why the floor read dark and
	# cool and why a floor colour could not be judged in it. Two lights, not three: this one drops to ambient duty, and a
	# warm light goes over the counter at pendant height. A third light waits for a render that shows it is needed.
	if kind == "cafe":
		o.light_energy = 0.22                     # ambient duty: enough to stop the room going black, not enough to be the key
		o.light_color = Color(1.0, 0.96, 0.90)    # near neutral: the warm light belongs over the counter, not overhead
		var cl := OmniLight3D.new()
		cl.name = "CounterLight"
		# counter runs x -3.38..2.15 with its top at 1.030; the pendants over it hang at z 1.94. The light sits at the
		# pendant line so the pools on the counter top are lit from where a person sees light coming from.
		cl.position = Vector3(-0.6, 2.55, 1.885)
		cl.light_color = Color(1.0, 0.84, 0.64)
		cl.light_energy = 1.7
		cl.omni_range = 4.5
		cl.omni_attenuation = 1.2
		add_child(cl)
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
			# 0.7 is main.gd's IN_AMBIENT_SCALE. Spelled out because Object.get() does not read a const, and a missing
			# const would have made this 0.0 - a room with no ambient at all whenever the Quality button changes tier.
			m.env.ambient_light_energy = float(Quality.cfg().int_ambient) * 0.7
	Quality.changed.connect(apply)
	tree_exiting.connect(func(): if Quality.changed.is_connected(apply): Quality.changed.disconnect(apply))
	apply.call()
	_door_backdrop()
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
	solids.append({"p": c, "s": size})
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

# The stair climb switches the player's physics off for its 1.2 s. If this room is freed mid-climb (exit, nested room, district reload) the player would stay frozen for good.
func _exit_tree() -> void:
	if not climbing: return
	var m = get_parent()
	if m != null and "player" in m and m.player != null: m.player.set_physics_process(true)
	climbing = false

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

# THE DOORWAY. Every interior model has a real hole in its -Z wall where the door is; the room is built 300 m out
# where the world is bare, so that hole showed green ground and sky. These three functions find the hole in the
# model's own vertices and put a picture of the street in it.

# Measure the openings in the model's -Z wall: the wall is the plane at the model's min z, and every gap in x is a hole
# in it (the door, and the shop windows either side of it). Each one gets the street picture, so nothing in that wall
# shows the bare ground the rooms are built on. Returns [[x0, x1, ytop, z], ...], the door first.
func _find_wall_holes(inst: Node3D) -> Array:
	var holes: Array = []
	var pts: Array[Vector3] = []
	_collect_verts(inst, pts)
	if pts.size() < 16: return holes
	var zmin := INF
	for p in pts: zmin = minf(zmin, p.z)
	var xs: Array[float] = []
	for p in pts:
		if p.z < zmin + 0.06: xs.append(p.x)
	if xs.size() < 8: return holes
	xs.sort()
	var cols: Array[float] = []
	for x in xs:
		if cols.is_empty() or absf(x - cols[cols.size() - 1]) > 0.02: cols.append(x)
	for i in range(cols.size() - 1):
		var x0 := cols[i]; var x1 := cols[i + 1]
		# A doorway or a shop window is between 0.35 and 2.6 m wide and its head is under 3.6 m. The column list also
		# carries panel seams and the ends of wall runs, and those are not openings; a picture in front of solid wall
		# costs a draw and is hidden by the wall itself, so this filter is about the draw count, not about looks.
		if x1 - x0 < 0.35 or x1 - x0 > 3.2: continue
		var ys: Array[float] = []
		for p in pts:
			if p.z < zmin + 0.06 and absf(p.x - x0) < 0.05: ys.append(p.y)
		var ytop := 2.8
		if not ys.is_empty():
			ys.sort()
			var wtop: float = ys[ys.size() - 1]
			var best := 0.0
			for y in ys:
				if y < wtop - 0.15 and y > best: best = y
			if best > 0.5: ytop = best
		if ytop > 3.6: continue
		holes.append([x0, x1, ytop, zmin])
	# the door (the gap the spec's door_x sits in) goes first
	holes.sort_custom(func(a, b): return absf((float(a[0]) + float(a[1])) * 0.5 - door_x) < absf((float(b[0]) + float(b[1])) * 0.5 - door_x))
	if holes.size() > 6: holes = holes.slice(0, 6)      # the door and the windows near it, not every seam in the wall
	return holes

# The picture, in the hole, facing into the room. Unshaded so the street keeps the daylight it was photographed in.
func _door_backdrop() -> void:
	if door_tex == null: return
	for h in _holes: _door_picture(h[0], h[1], h[2], h[3])

func _door_picture(x0: float, x1: float, ytop: float, z: float) -> void:
	var w := x1 - x0
	var h := maxf(ytop, 1.0)
	var q := MeshInstance3D.new(); q.name = "DoorView"
	var pm := PlaneMesh.new(); pm.size = Vector2(w, h); q.mesh = pm
	q.rotation.x = -PI / 2.0                    # PlaneMesh lies flat; this stands it up facing +Z, into the room
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = door_tex
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# the photo is 16:9 and a doorway is tall, so show the middle strip of it rather than squashing the street
	var ta := float(door_tex.get_width()) / maxf(float(door_tex.get_height()), 1.0)
	var qa := w / h
	var sx := 1.0; var sy := 1.0; var ox := 0.0; var oy := 0.0
	if ta > qa:
		sx = qa / ta; ox = (1.0 - sx) * 0.5
	else:
		sy = ta / qa; oy = (1.0 - sy) * 0.5
	# a PlaneMesh stands up with its picture upside down (the first render showed the street's awning under the shop),
	# so the v axis is flipped here: v' = (1 - v) * sy + oy
	mat.uv1_scale = Vector3(sx, -sy, 1.0)
	mat.uv1_offset = Vector3(ox, sy + oy, 0.0)
	q.material_override = mat
	q.position = Vector3((x0 + x1) * 0.5, h * 0.5, z - 0.01)
	add_child(q)

func _collect_verts(n: Node, out: Array[Vector3]) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c.mesh != null:
			var xf: Transform3D = global_transform.affine_inverse() * (c as Node3D).global_transform
			for s in c.mesh.get_surface_count():
				var arr: Array = c.mesh.surface_get_arrays(s)
				if arr.size() <= Mesh.ARRAY_VERTEX: continue
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for p in v: out.append(xf * p)
		_collect_verts(c, out)
