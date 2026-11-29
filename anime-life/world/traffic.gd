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
const LOD := [[0.0, 24.0, ""], [24.0, 52.0, "_lod1"], [52.0, 1000.0, "_lod2"]]
var cars: Array = []
# Parked cars: a small pool that always sits in the nearest Hotaru parking slots (174 slots, never all drawn). LOD1 then LOD2, no hero mesh, no collider.
const PARKED_MODELS := ["car_hatch", "car_suv", "car_kei_van", "van_micro", "truck_pickup", "car_taxi"]
const PARK_REFRESH := 8.0
var slots: Array = []
var parked: Array = []
var park_ref := Vector3(1e9, 0, 1e9)
var player: Node3D

func build(count: int, player_node: Node3D) -> void:
	player = player_node
	var far: float = float(Quality.cfg().draw_dist)
	var pd = JSON.parse_string(FileAccess.get_file_as_string("res://data/parking_v2.json"))
	if pd != null: slots = pd.slots
	for i in int(Quality.cfg().get("parked", 0)):
		var pn := Node3D.new(); pn.name = "Parked%d" % i
		var pm: String = PARKED_MODELS[i % PARKED_MODELS.size()]
		for lv in [[0.0, 52.0, "_lod1"], [52.0, 1000.0, "_lod2"]]:
			var ps = load(DIR + pm + lv[2] + ".glb")
			if ps == null: continue
			var inst: Node3D = ps.instantiate(); pn.add_child(inst)
			for g in inst.find_children("*", "GeometryInstance3D", true, false):
				g.visibility_range_begin = lv[0]; g.visibility_range_end = minf(lv[1], far)
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pn.visible = false; add_child(pn); parked.append(pn)
	for i in count:
		var r: Dictionary = ROUTES[i % ROUTES.size()]
		var model: String = MODELS[i % MODELS.size()]
		var n := Node3D.new(); n.name = "Car%d_%s" % [i, model]
		var ok := false
		for lv in LOD:
			var ps = load(DIR + model + lv[2] + ".glb")
			if ps == null: continue
			var inst: Node3D = ps.instantiate(); n.add_child(inst); ok = true
			if model in FRONT_PLUS_Z: inst.rotation_degrees.y = 180.0
			for g in inst.find_children("*", "GeometryInstance3D", true, false):
				g.visibility_range_begin = lv[0]
				g.visibility_range_end = minf(lv[1], far)
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not ok: n.queue_free(); continue
		add_child(n)
		var dir := signf(float(r.b) - float(r.a))
		var span := absf(float(r.b) - float(r.a))
		cars.append({"n": n, "r": r, "dir": dir, "t": fmod(float(i) * 37.0 + 13.0, span), "v": SPEED})

func _refresh_parked(pp: Vector3) -> void:
	if parked.is_empty() or slots.is_empty(): return
	if Vector2(pp.x - park_ref.x, pp.z - park_ref.z).length() < PARK_REFRESH: return
	park_ref = pp
	var idx := range(slots.size())
	idx.sort_custom(func(a, b): return Vector2(slots[a][0] - pp.x, slots[a][1] - pp.z).length_squared() < Vector2(slots[b][0] - pp.x, slots[b][1] - pp.z).length_squared())
	for i in parked.size():
		var s: Array = slots[idx[i]]
		var n: Node3D = parked[i]
		n.position = Vector3(s[0], 0.0, s[1]); n.rotation_degrees.y = s[2]; n.visible = true

func _process(dt: float) -> void:
	if player == null: return
	var pp := player.global_position
	_refresh_parked(pp)
	for c in cars:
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
		n.position = pos
		# Hotaru vehicles face -Z at yaw 0
		n.rotation.y = (0.0 if c.dir < 0.0 else PI) if r.axis == "z" else (-PI / 2.0 if c.dir > 0.0 else PI / 2.0)
