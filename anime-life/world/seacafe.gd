extends Node3D
# Beach cafe SEA1 (Hotaru v1.0.1) at (-135, 0, -172) yaw 0: model + collider boxes from her json (same field layout as the hotel)
const POS := Vector3(-135.0, 0.0, -172.0)
func build() -> void:
	name = "SeaCafe"; position = POS
	var ps = load("res://assets/models/seafront/beach_cafe_pavilion.glb")
	if ps == null: push_error("seacafe: missing glb"); return
	var n: Node3D = ps.instantiate(); n.name = "beach_cafe_pavilion"; add_child(n)
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).visibility_range_end = float(Quality.cfg().draw_dist)   # 1.0 x the tier draw distance: the hotel has about 10 draws, keep it out of the budget spots
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sea/beach_cafe_pavilion_colliders.json"))
	var body := StaticBody3D.new(); body.name = "CafeBody"; add_child(body)
	var lv: Array = doc.levels_slab_top_y
	for k in ["walls", "slabs", "props_exterior", "interior_walls", "furniture"]:
		for b in doc[k]:
			var y: float = b.centre[1] + (float(lv[int(b.level)]) if k == "furniture" else 0.0)
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(b.size[0], b.size[1], b.size[2]); cs.shape = bx
			cs.transform = Transform3D(Basis.IDENTITY, Vector3(b.centre[0], y, b.centre[2])); body.add_child(cs)
