# THE MATERIAL OVERRIDES THE ROOM ACTUALLY DRAWS WITH. The lamp's glowing face dims with the 0.85 shade, so it is inside
# one of these five materials; this prints the facts that say which, and which of them may be multiplied.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 120: await process_frame
	m.enter("cafe", Vector3(9.6, 0.0, -4.0))
	for i: int in 30: await process_frame
	for n in m.interior.find_children("*", "MeshInstance3D", true, false):
		var g := n as MeshInstance3D
		var mat: Material = g.material_override
		if mat == null: continue
		if mat is StandardMaterial3D:
			var s := mat as StandardMaterial3D
			var c := s.albedo_color
			print("OVR %-22s std emis=%s e=%.2f ec=(%.2f,%.2f,%.2f) alb=(%.2f,%.2f,%.2f) vcol=%s unshaded=%s tex=%s transp=%d" % [
				String(g.name), str(s.emission_enabled), s.emission_energy_multiplier, s.emission.r, s.emission.g, s.emission.b,
				c.r, c.g, c.b, str(s.vertex_color_use_as_albedo), str(s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED),
				str(s.albedo_texture != null), int(s.transparency)])
		else:
			print("OVR %-22s %s" % [String(g.name), mat.get_class()])
	quit(0)
