# EVERY SURFACE THE ROOM DRAWS, with the material facts that decide whether the 0.85 shade may touch it. Written to find
# the lamp's glowing face: it dims with the shade, so it is inside one of the shaded meshes.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 120: await process_frame
	m.enter("cafe", Vector3(9.6, 0.0, -4.0))
	for i: int in 30: await process_frame
	for n in m.interior.find_children("*", "MeshInstance3D", true, false):
		var g := n as MeshInstance3D
		if g.mesh == null: continue
		for i: int in g.mesh.get_surface_count():
			var mat: Material = g.get_surface_override_material(i)
			if mat == null: mat = g.mesh.surface_get_material(i)
			if mat is StandardMaterial3D:
				var s := mat as StandardMaterial3D
				var c := s.albedo_color
				print("SURF %-24s s%d std emis=%s e=%.2f ec=%s alb=(%.2f,%.2f,%.2f) shade=%d unshaded=%s tex=%s" % [
					String(g.name), i, str(s.emission_enabled), s.emission_energy_multiplier,
					str(s.emission), c.r, c.g, c.b, int(s.shading_mode), str(s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED),
					str(s.albedo_texture != null)])
			else:
				print("SURF %-24s s%d %s" % [String(g.name), i, mat.get_class() if mat != null else "null"])
	quit(0)
