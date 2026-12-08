extends SceneTree
func _initialize() -> void:
	var inst: Node3D = (load("res://assets/models/easttown/et_house_4_green_bungalow.glb") as PackedScene).instantiate()
	root.add_child(inst)
	for i in 4: await process_frame
	var meshes: Array = []
	if inst is MeshInstance3D: meshes.append(inst)
	meshes.append_array(inst.find_children("*", "MeshInstance3D", true, false))
	for mi in meshes:
		var m3 := mi as MeshInstance3D
		for s in m3.mesh.get_surface_count():
			var a := m3.mesh.surface_get_arrays(s)
			var cc = a[Mesh.ARRAY_COLOR]
			if cc == null: print("ALPHA surface %d has no COLOR_0" % s); continue
			var hist := {}
			var rgb := {}
			for c in (cc as PackedColorArray):
				var k := "%.3f" % c.a
				hist[k] = int(hist.get(k, 0)) + 1
				var r := "%.2f,%.2f,%.2f" % [c.r, c.g, c.b]
				rgb[r] = int(rgb.get(r, 0)) + 1
			print("ALPHA surface %d: %d verts, alpha histogram %s, %d distinct rgb" % [s, (cc as PackedColorArray).size(), hist, rgb.size()])
	quit()
