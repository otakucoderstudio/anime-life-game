extends Node3D
# Seafront hotel H6 (Hotaru v1 stage 4) at (99, 0, -172) yaw 0. Shell + lobby + back-of-house always loaded; floors 2-4 and the roof load as chunks when the player is near.
const POS := Vector3(99.0, 0.0, -172.0)
const DIR := "res://assets/models/seafront/"
const LOAD_R := 30.0
const FREE_R := 45.0
var chunks := {}   # name -> Node3D
var doc: Dictionary
var body: StaticBody3D

func build() -> void:
	name = "SeaHotel"; position = POS
	doc = JSON.parse_string(FileAccess.get_file_as_string("res://data/sea/seafront_hotel_colliders.json"))
	for nm in ["seafront_hotel", "seafront_hotel_interior_boh"]: _load(nm)
	body = StaticBody3D.new(); body.name = "HotelBody"; add_child(body)
	var lv: Array = doc.levels_slab_top_y
	for k in ["walls", "slabs", "props_exterior"]:
		for b in doc[k]: _box(Vector3(b.centre[0], b.centre[1], b.centre[2]), Vector3(b.size[0], b.size[1], b.size[2]))
	for b in doc.interior_walls: _box(Vector3(b.centre[0], b.centre[1], b.centre[2]), Vector3(b.size[0], b.size[1], b.size[2]))
	for b in doc.furniture:   # furniture y is measured from the floor of its level
		_box(Vector3(b.centre[0], b.centre[1] + float(lv[int(b.level)]), b.centre[2]), Vector3(b.size[0], b.size[1], b.size[2]))
	for s in doc.stairs_runs: _stair(s)

func _load(nm: String) -> void:
	var ps = load(DIR + nm + ".glb")
	if ps == null: push_error("seahotel: missing " + nm); return
	var n: Node3D = ps.instantiate(); n.name = nm; add_child(n); chunks[nm] = n
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).visibility_range_end = 400.0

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
	var p: Vector3 = (m.player as Node3D).global_position
	var d := Vector2(p.x - POS.x, p.z - POS.z).length()
	if d < LOAD_R:
		for nm in ["seafront_hotel_interior_f2", "seafront_hotel_interior_f3", "seafront_hotel_interior_f4", "seafront_hotel_interior_roof"]:
			if not chunks.has(nm): _load(nm)
	elif d > FREE_R:
		for nm in ["seafront_hotel_interior_f2", "seafront_hotel_interior_f3", "seafront_hotel_interior_f4", "seafront_hotel_interior_roof"]:
			if chunks.has(nm): (chunks[nm] as Node).queue_free(); chunks.erase(nm)
