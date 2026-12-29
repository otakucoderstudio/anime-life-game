# WHICH SURFACE IS GREEN? The room mesh has several surfaces and one material each. This prints every surface's
# material and albedo, so a green face is named by surface index rather than guessed from a picture.
extends SceneTree
func _initialize() -> void:
	var want := OS.get_environment("KIT")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == want and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 6: await process_frame
	var room: Node3D = m.get("interior") as Node3D
	for n in room.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or String(mi.name) != want: continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			var alb := "-"
			var tex := "-"
			var cull := -9
			if mat is StandardMaterial3D:
				alb = str((mat as StandardMaterial3D).albedo_color)
				tex = "yes" if (mat as StandardMaterial3D).albedo_texture != null else "no"
				cull = (mat as StandardMaterial3D).cull_mode
			var idx = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			print("ROOMSURF %-18s surface %d  tris %d  albedo %s  texture %s  cull %d  mat %s" % [want, s, (idx.size() / 3 if idx != null else 0), alb, tex, cull, str(mat)])
	quit()
