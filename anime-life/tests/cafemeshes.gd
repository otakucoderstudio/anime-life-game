extends SceneTree
# List every mesh the cafe GLB actually brings in, with its bounds and material. The menu board did not show up as a colour
# group in the shell's triangles, so the question is whether it is its own mesh with its own material.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/cafemeshes.gd
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	var room: Node3D = m.interior
	print("--- every MeshInstance3D in the cafe ---")
	for n in room.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var mats: Array = []
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(s)
			mats.append(mat.resource_name if mat != null else "none")
		var bb: AABB = mi.get_aabb()
		print(String(mi.name), "  surfaces=", mi.mesh.get_surface_count(), "  tris=", mi.mesh.surface_get_array_len(0) / 3,
			"  mats=", mats, "  aabb x ", "%.2f" % bb.position.x, "..", "%.2f" % bb.end.x,
			" y ", "%.2f" % bb.position.y, "..", "%.2f" % bb.end.y,
			" z ", "%.2f" % bb.position.z, "..", "%.2f" % bb.end.z)
	quit()
