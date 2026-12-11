extends Node3D
# Seafront hotel H6 (Hotaru v1 stage 4) at (99, 0, -172) yaw 0. Shell + lobby + back-of-house always loaded; floors 2-4 and the roof load as chunks when the player is near.
const POS := Vector3(99.0, 0.0, -172.0)
const DIR := "res://assets/models/seafront/"
const LOAD_R := 30.0
const FREE_R := 45.0
var chunks := {}   # name -> Node3D
var doc: Dictionary
var body: StaticBody3D
var em_night := []   # em_night_windows, em_lobby_glow: shown only while the street lamps are on
var door_ap := []
var door_open := false
const CHUNK_ORDER := ["seafront_hotel_interior_f2", "seafront_hotel_interior_f3", "seafront_hotel_interior_f4", "seafront_hotel_interior_roof"]

func build() -> void:
	name = "SeaHotel"; position = POS
	doc = JSON.parse_string(FileAccess.get_file_as_string("res://data/sea/seafront_hotel_colliders.json"))
	_load_main(); _load("seafront_hotel_interior_boh")
	Quality.changed.connect(func():
		var want := _main_name()
		if not chunks.has(want):
			for k in ["seafront_hotel", "seafront_hotel_opaque_lowq"]:
				if chunks.has(k): (chunks[k] as Node).queue_free(); chunks.erase(k)
			_load_main())
	body = StaticBody3D.new(); body.name = "HotelBody"; add_child(body)
	var lv: Array = doc.levels_slab_top_y
	for k in ["walls", "slabs", "props_exterior"]:
		for b in doc[k]: _box(Vector3(b.centre[0], b.centre[1], b.centre[2]), Vector3(b.size[0], b.size[1], b.size[2]))
	for b in doc.interior_walls: _box(Vector3(b.centre[0], b.centre[1], b.centre[2]), Vector3(b.size[0], b.size[1], b.size[2]))
	for b in doc.furniture:   # furniture y is measured from the floor of its level
		_box(Vector3(b.centre[0], b.centre[1] + float(lv[int(b.level)]), b.centre[2]), Vector3(b.size[0], b.size[1], b.size[2]))
	for s in doc.stairs_runs: _stair(s)

# Economy tier uses Hotaru's opaque single-material fallback (no glass nodes), the other tiers the glass version
func _main_name() -> String:
	return "seafront_hotel_opaque_lowq" if int(Quality.tier) == 0 else "seafront_hotel"
func _load_main() -> void:
	_load(_main_name())
	var n: Node = chunks.get(_main_name())
	if n != null:
		em_night = [n.find_child("em_night_windows", true, false), n.find_child("em_lobby_glow", true, false)]
		door_ap = n.find_children("*", "AnimationPlayer", true, false)
		for e in em_night: if e != null: (e as Node3D).visible = false

func _load(nm: String) -> void:
	var ps = load(DIR + nm + ".glb")
	if ps == null: push_error("seahotel: missing " + nm); return
	var n: Node3D = ps.instantiate(); n.name = nm; add_child(n); chunks[nm] = n
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).visibility_range_end = float(Quality.cfg().draw_dist)   # 1.0 x the tier draw distance: the hotel has about 10 draws, keep it out of the budget spots

func _box(c: Vector3, sz: Vector3, rot_x := 0.0) -> void:
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = sz; cs.shape = bx
	cs.transform = Transform3D(Basis(Vector3.RIGHT, rot_x), c); body.add_child(cs)

func _stair(s: Dictionary) -> void:
	var w: float = s.width; var r: float = s.riser; var t: float = s.tread
	for f in s.flights:
		if f.has("landing"):
			var l: Dictionary = f.landing
			_box(Vector3(l.centre[0], l.centre[1] - 0.1, l.centre[2]), Vector3(l.size[0], 0.2, l.size[2]))
		else:
			var st := Vector3(f.start[0], f.start[1], f.start[2]); var d := Vector3(f.direction[0], f.direction[1], f.direction[2])
			var run: float = f.steps * t; var rise: float = f.steps * r
			var mid := st + d * run * 0.5 + Vector3(0, rise * 0.5, 0)
			var len := sqrt(run * run + rise * rise)
			# ramp along local Z: tilt about X so that +Z rises toward the flight direction
			var yaw := atan2(d.x, d.z)
			var tilt := -atan2(rise, run)
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(w, 0.2, len); cs.shape = bx
			cs.transform = Transform3D(b, mid - b.y * 0.1); body.add_child(cs)

func _process(_dt: float) -> void:
	var m := get_parent().get_parent()
	if m == null or m.get("player") == null: return
	var pp: Vector3 = (m.player as Node3D).global_position
	var d := Vector2(pp.x - POS.x, pp.z - POS.z).length()
	if d < LOAD_R:
		for nm in CHUNK_ORDER:   # one chunk per frame, bottom to top, so a stair rail never shows without the floor above it
			if not chunks.has(nm): _load(nm); break
	elif d > FREE_R:
		for nm in CHUNK_ORDER:
			if chunks.has(nm): (chunks[nm] as Node).queue_free(); chunks.erase(nm)
	var nl = m.get("night_lights")
	var on: bool = nl != null and float(nl.get("_on")) > 0.01
	for e in em_night: if e != null and (e as Node3D).visible != on: (e as Node3D).visible = on
	# front door: slide open when the player is within 6 m of the entrance, close behind
	var near: bool = Vector2(pp.x - POS.x, pp.z - (POS.z - 5.0)).length() < 6.0
	if near != door_open:
		door_open = near
		for ap in door_ap:
			if not is_instance_valid(ap): continue
			if near: (ap as AnimationPlayer).play("doors_open")
			else: (ap as AnimationPlayer).play("doors_open", -1, -1.0, true)
