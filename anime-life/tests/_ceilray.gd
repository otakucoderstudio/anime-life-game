# WHAT IS THAT DARK ANGULAR SHAPE NEAR THE CEILING? A lamp that is off is not a problem; a hole in the ceiling is.
# Rays straight up from a grid inside the room, printing what each one meets and at what height.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var doors: Array = m.get("doors")
	var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr)
	m.call("_enter_seamless", dr)
	for i: int in 8: await process_frame
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for x in [269.0, 269.96, 271.0, 272.0, 273.0]:
		var row := ""
		for z in [-100.2, -101.5, -103.0]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.0, z), Vector3(x, 8.0, z))
			q.collide_with_areas = false
			var r: Dictionary = sp.intersect_ray(q)
			row += "  x%.1f z%.1f -> %s" % [x, z, ("y %.3f" % (r.position as Vector3).y) if not r.is_empty() else "NOTHING to 8.0 m"]
		print("CEIL%s" % row)
	# and what the room's own nodes call a ceiling: the tallest thing inside the footprint
	var it = m.get("interior")
	var lo := 99.0; var hi := -99.0
	for c in (it as Node).find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()
		lo = minf(lo, a.position.y); hi = maxf(hi, a.end.y)
	print("CEIL room meshes span y %.4f .. %.4f  (%d meshes)" % [lo, hi, (it as Node).find_children("*", "MeshInstance3D", true, false).size()])
	for c in (it as Node).find_children("*", "Light3D", true, false):
		var l := c as Light3D
		print("CEIL light %s at %s  visible %s" % [str(l.name), str(l.global_position), str(l.visible)])
	quit()
