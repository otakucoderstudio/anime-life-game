extends Node3D
# Corporate office tower C1 (Hotaru final v1) at (141, 0, -124) yaw 0, front toward -Z. Replaces the corp_b_stepped placeholder at x 141.
const POS := Vector3(141.0, 0.0, -124.0)
var doc: Dictionary
var body: StaticBody3D
var model: Node3D
var model_name := ""
var lit: Node3D
var door_ap := []
var door_open := false

func build() -> void:
	name = "CorpOffice"; position = POS
	doc = JSON.parse_string(FileAccess.get_file_as_string("res://data/corp/corporate_office_tower_colliders.json"))
	_load_model()
	Quality.changed.connect(func(): if model_name != _want(): model.queue_free(); _load_model())
	body = StaticBody3D.new(); body.name = "OfficeBody"; add_child(body)
	var lv: Array = doc.levels_slab_top_y
	for k in ["walls", "slabs", "props_exterior"]:
		for b in doc[k]: _box(Vector3(b.centre[0], b.centre[1], b.centre[2]), Vector3(b.size[0], b.size[1], b.size[2]))
	for b in doc.interior_walls:   # in this json the y of interior walls is measured from the floor of their level too (the hotel json uses absolute y)
		_box(Vector3(b.centre[0], b.centre[1] + float(lv[int(b.level)]), b.centre[2]), Vector3(b.size[0], b.size[1], b.size[2]))
	for b in doc.furniture:   # furniture y is measured from the floor of its level
		_box(Vector3(b.centre[0], b.centre[1] + float(lv[int(b.level)]), b.centre[2]), Vector3(b.size[0], b.size[1], b.size[2]))
	for s in doc.stairs_runs: _stair(s)

func _want() -> String:
	return "corporate_office_tower_opaque_lowq" if int(Quality.tier) == 0 else "corporate_office_tower"

func _load_model() -> void:
	model_name = _want()
	var ps = load("res://assets/models/corporate/" + model_name + ".glb")
	if ps == null: push_error("corpoffice: missing glb"); return
	model = ps.instantiate(); model.name = model_name; add_child(model)
	for g in model.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).visibility_range_end = float(Quality.cfg().draw_dist) * 1.5   # a 19.6 m tower reads from further than a house
	lit = model.find_child("lit_floors", true, false)
	if lit != null: lit.visible = false
	door_ap = model.find_children("*", "AnimationPlayer", true, false)

func _box(c: Vector3, sz: Vector3) -> void:
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = sz; cs.shape = bx
	cs.transform = Transform3D(Basis.IDENTITY, c); body.add_child(cs)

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
			var b := Basis(Vector3.UP, atan2(d.x, d.z)) * Basis(Vector3.RIGHT, -atan2(rise, run))
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(w, 0.2, len); cs.shape = bx
			cs.transform = Transform3D(b, mid - b.y * 0.1); body.add_child(cs)

func _process(_dt: float) -> void:
	var m := get_parent().get_parent()
	if m == null or m.get("player") == null: return
	var pp: Vector3 = (m.player as Node3D).global_position
	var nl = m.get("night_lights")
	var on: bool = nl != null and float(nl.get("_on")) > 0.01
	if lit != null and lit.visible != on: lit.visible = on
	var near: bool = Vector2(pp.x - POS.x, pp.z - (POS.z - 6.0)).length() < 6.0
	if near != door_open:
		door_open = near
		for ap in door_ap:
			if not is_instance_valid(ap): continue
			if near: (ap as AnimationPlayer).play("doors_open")
			else: (ap as AnimationPlayer).play("doors_open", -1, -1.0, true)
