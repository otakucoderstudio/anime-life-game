extends Node3D
# Simple street traffic: Hotaru vehicles drive fixed lanes (no physics). Left-hand traffic, as the old game (driver faces +Z: car sits at +X).
# Each vehicle is hero mesh near, LOD1 and LOD2 farther out (visibility ranges, no per-frame scripts for LOD). Count comes from the quality tier.
# Cars have no collider (player walks through); a car brakes when the player stands in its lane within BRAKE_DIST.
const DIR := "res://assets/models/vehicles/"
const MODELS := ["car_taxi", "bus_city", "car_hatch", "car_suv", "car_kei_van", "van_micro", "truck_pickup", "emerg_police", "truck_box", "emerg_ambulance", "emerg_firetruck"]
# Hotaru says civ-b2 models face +Z, but renders show their headlights toward +Z only after a 180 turn, so they already face -Z like the rest.
# Leave this list empty unless a model is seen driving backwards.
const FRONT_PLUS_Z := []
const LANE_OFF := 2.15  # Hotaru lanes_v1.json: lane centre 2.15 m from the road centre (was 4.6, which sat in the parking lane)
const SPEED := 7.0
const SB := preload("res://world/speed_bumps.gd")
const BRAKE_DIST := 9.0
# axis z: the car moves along Z at x = at + LANE_OFF*dir, from z0 to z1 (dir = sign of travel). axis x mirrors it.
const ROUTES := [
	{"axis": "z", "at": 0.0, "a": 4.0, "b": -110.0},
	{"axis": "z", "at": 0.0, "a": -110.0, "b": 4.0},
	{"axis": "x", "at": -100.0, "a": -110.0, "b": 110.0},
	{"axis": "x", "at": -100.0, "a": 110.0, "b": -110.0},
	{"axis": "z", "at": -70.0, "a": 4.0, "b": -110.0},
	{"axis": "z", "at": 70.0, "a": -110.0, "b": 4.0},
]
# Emergency vehicles (police, ambulance, firetruck) always run with the lightbar flashing (Hotaru driving pack v1.2b, a/b swap) and a French two-tone siren
# (assets/audio/vehicles/CREDITS_sirens.md). The bar and the siren only exist near the player, so far away they cost nothing.
const BAR := {"emerg_police": "police", "emerg_ambulance": "ambulance", "emerg_firetruck": "firetruck"}
const SIREN := {"emerg_police": "siren_police", "emerg_ambulance": "siren_ambulance_a", "emerg_firetruck": "siren_firetruck"}
const BAR_R := 32.0
const SIREN_R := 40.0
const FLASH := 0.25
var flash_t := 0.0
var lamp_mounts := {}
const LOD := [[0.0, 24.0, ""], [24.0, 52.0, "_lod1"], [52.0, 1000.0, "_lod2"]]
var cars: Array = []
# Parked cars: a small pool that always sits in the nearest Hotaru parking slots (174 slots, never all drawn). LOD1 then LOD2, no hero mesh, no collider.
const PARKED_MODELS := ["car_hatch", "car_suv", "car_kei_van", "van_micro", "truck_pickup", "car_taxi"]
const PARK_REFRESH := 8.0
var slots: Array = []
var parked: Array = []
var park_ref := Vector3(1e9, 0, 1e9)
var player: Node3D

# Re-apply draw distance after a quality switch (the first value of each range is remembered in meta vr0)
func apply_draw_dist() -> void:
	var far: float = float(Quality.cfg().draw_dist)
	for g in find_children("*", "GeometryInstance3D", true, false):
		if not g.has_meta("vr0"): continue
		g.visibility_range_end = minf(float(g.get_meta("vr0")), far)

func build(count: int, player_node: Node3D) -> void:
	player = player_node
	if not Quality.changed.is_connected(apply_draw_dist): Quality.changed.connect(apply_draw_dist)
	var far: float = float(Quality.cfg().draw_dist)
	var pd = JSON.parse_string(FileAccess.get_file_as_string("res://data/parking_v2.json"))
	if pd != null: slots = pd.slots
	for i in int(Quality.cfg().get("parked", 0)):
		var pn := Node3D.new(); pn.name = "Parked%d" % i
		var pm: String = PARKED_MODELS[i % PARKED_MODELS.size()]
		for lv in [[0.0, 52.0, "_lod1"], [52.0, 1000.0, "_lod2"]]:
			var ps = load(DIR + ("car_hatch_sky_v8low_1" if (pm == "car_hatch" and lv[2] == "_lod1") else pm + lv[2]) + ".glb")
			if ps == null: continue
			var inst: Node3D = ps.instantiate(); pn.add_child(inst); _merge_parts(inst)
			for g in inst.find_children("*", "GeometryInstance3D", true, false):
				g.visibility_range_begin = lv[0]; g.set_meta("vr0", lv[1]); g.visibility_range_end = minf(lv[1], far)
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pn.visible = false; add_child(pn); parked.append(pn)
	for i in count:
		var r: Dictionary = ROUTES[i % ROUTES.size()]
		var model: String = MODELS[i % MODELS.size()]
		var n := Node3D.new(); n.name = "Car%d_%s" % [i, model]
		var ok := false
		for lv in LOD:
			var mp: String = DIR + model + lv[2] + ".glb"
			if lv[2] == "":
				# Hotaru vehicles round 4: hatchback v3 (3 colourways) on all tiers, bus v11 (9k tris, 5 surfaces) on High only; the old bus stays on Economy and Balanced
				if model == "car_hatch": mp = DIR + "car_hatch_%s_v8low_1.glb" % ["coral", "cream", "sky"][i % 3]   # Hotaru v8 low (3.7k tris) for traffic
				elif model == "bus_city" and bool(Quality.cfg().get("bus_v11", false)): mp = DIR + "bus_city_v11.glb"
			var ps = load(mp)
			if ps == null: continue
			var inst: Node3D = ps.instantiate(); n.add_child(inst); _merge_parts(inst); ok = true
			if model in FRONT_PLUS_Z: inst.rotation_degrees.y = 180.0
			for g in inst.find_children("*", "GeometryInstance3D", true, false):
				g.visibility_range_begin = lv[0]
				g.set_meta("vr0", lv[1]); g.visibility_range_end = minf(lv[1], far)
				# moving cars cast: a car crossing the road with no shadow under it is the most obvious tell that the
				# street is flat. Parked cars and the light bars stay off, they are decoration and never move.
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if not ok: n.queue_free(); continue
		add_child(n)
		var dir := signf(float(r.b) - float(r.a))
		var span := absf(float(r.b) - float(r.a))
		var car := {"n": n, "r": r, "dir": dir, "t": fmod(float(i) * 37.0 + 13.0, span), "v": SPEED, "model": model}
		if BAR.has(model): _emergency(n, model, car)
		cars.append(car)

# Hotaru's car models come as about 34 separate parts (body, glass, wheels, interior), and every part is a draw call:
# one traffic car cost 34 draws, and the alley views carried two of them at once. NPC cars animate nothing per part, so
# each car is merged into one mesh per material on spawn. The player's own car keeps its parts (doors, wheels, needles).
func _merge_parts(inst: Node3D) -> void:
	var parts := inst.find_children("*", "MeshInstance3D", true, false)
	if parts.size() < 2: return
	var inv: Transform3D = inst.global_transform.affine_inverse()
	var tools := {}
	var mats := {}
	for p in parts:
		var mi := p as MeshInstance3D
		if mi.mesh == null: continue
		for si in mi.mesh.get_surface_count():
			var m = mi.mesh.surface_get_material(si)
			var key: String = String(m.resource_name) if m != null else "none"
			var st = tools.get(key)
			if st == null:
				st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
				if m != null: st.set_material(m)
				tools[key] = st; mats[key] = m
			st.append_from(mi.mesh, si, inv * mi.global_transform)
		mi.get_parent().remove_child(mi); mi.queue_free()
	for key in tools:
		var mesh: ArrayMesh = tools[key].commit()
		if mesh == null or mesh.get_surface_count() == 0: continue
		var out := MeshInstance3D.new(); out.name = "merged_" + key
		out.mesh = mesh
		if mats[key] != null: out.material_override = null
		inst.add_child(out)

func _emergency(n: Node3D, model: String, car: Dictionary) -> void:
	if lamp_mounts.is_empty(): lamp_mounts = JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicle_lamp_mounts.json"))
	var lb: Dictionary = lamp_mounts[model].lightbar
	var bar := Node3D.new(); bar.name = "Lightbar"; bar.position = Vector3(lb.x, lb.y, lb.z); bar.visible = false; n.add_child(bar)
	for ab in ["a", "b"]:
		var g: Node3D = (load("res://assets/models/driving/veh_lightbar_%s_%s.glb" % [BAR[model], ab]) as PackedScene).instantiate()
		g.name = ab; bar.add_child(g)
		for gi in g.find_children("*", "GeometryInstance3D", true, false): gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := AudioStreamPlayer3D.new(); sp.name = "Siren"
	var st: AudioStreamOggVorbis = (load("res://assets/audio/vehicles/%s.ogg" % SIREN[model]) as AudioStreamOggVorbis).duplicate()
	st.loop = true; sp.stream = st; sp.max_distance = SIREN_R; sp.unit_size = 8.0; sp.volume_db = -4.0; n.add_child(sp)
	car["bar"] = bar; car["siren"] = sp

func _refresh_parked(pp: Vector3) -> void:
	if parked.is_empty() or slots.is_empty(): return
	if Vector2(pp.x - park_ref.x, pp.z - park_ref.z).length() < PARK_REFRESH: return
	park_ref = pp
	var idx := range(slots.size())
	idx.sort_custom(func(a, b): return Vector2(slots[a][0] - pp.x, slots[a][1] - pp.z).length_squared() < Vector2(slots[b][0] - pp.x, slots[b][1] - pp.z).length_squared())
	for i in mini(parked.size(), idx.size()):
		var s: Array = slots[idx[i]]
		var n: Node3D = parked[i]
		n.position = Vector3(s[0], 0.0, s[1]); n.rotation_degrees.y = s[2]; n.visible = true

func _process(dt: float) -> void:
	if player == null: return
	var pp := player.global_position
	_refresh_parked(pp)
	flash_t += dt
	var ab_a: bool = fposmod(flash_t, FLASH * 2.0) < FLASH
	for c in cars:
		if c.has("bar"):
			var dist: float = (c.n as Node3D).global_position.distance_to(pp)
			var near: bool = dist < BAR_R and (c.n as Node3D).visible
			var bar: Node3D = c.bar
			bar.visible = near
			if near:
				bar.get_node("a").visible = ab_a; bar.get_node("b").visible = not ab_a
			var sp: AudioStreamPlayer3D = c.siren
			if dist < SIREN_R and not sp.playing: sp.play()
			elif dist >= SIREN_R + 5.0 and sp.playing: sp.stop()
		var r: Dictionary = c.r
		var along: float = float(r.a) + c.dir * c.t           # position on the driving axis
		var lane: float = float(r.at) + (LANE_OFF if r.axis == "z" else -LANE_OFF) * c.dir
		var pos := Vector3(lane, 0.0, along) if r.axis == "z" else Vector3(along, 0.0, lane)
		# brake for the player standing in the lane ahead
		var pa: float = pp.z if r.axis == "z" else pp.x
		var pl: float = pp.x if r.axis == "z" else pp.z
		var ahead: float = (pa - along) * c.dir
		var want := SPEED
		if ahead > 0.0 and ahead < BRAKE_DIST and absf(pl - lane) < 2.6: want = 0.0
		c.v = move_toward(c.v, want, dt * 10.0)
		c.t += c.v * dt
		if c.t > absf(float(r.b) - float(r.a)): c.t = 0.0
		var n: Node3D = c.n
		pos.y = n.position.y   # keep the bump ride height from the last frame
		n.position = pos
		# Hotaru vehicles face -Z at yaw 0
		n.rotation.y = (0.0 if c.dir < 0.0 else PI) if r.axis == "z" else (-PI / 2.0 if c.dir > 0.0 else PI / 2.0)
		if SB.instance != null and (n.visible):
			c.v = SB.instance.vehicle_step(n, c.v, dt, 0.0)   # NPC cars slow down and ride over speed bumps like the player's
