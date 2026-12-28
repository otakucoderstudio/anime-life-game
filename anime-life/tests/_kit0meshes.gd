extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 30: await process_frame
	for p in ["res://assets/models/easttown/interiors/et_house_1_int.glb", "res://assets/models/easttown/et_house_1_sand_shed.glb"]:
		var n: Node3D = (load(p) as PackedScene).instantiate()
		var nulls := 0; var total := 0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			total += 1
			if (mi as MeshInstance3D).mesh == null:
				nulls += 1
				print("MESHES null mesh: ", (mi as MeshInstance3D).name)
		print("MESHES %s: %d instances, %d null" % [p.get_file(), total, nulls])
		n.free()
	quit()
