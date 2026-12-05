extends SceneTree
# face close-up of one character at the current tier plus a dump of its materials. env OUT, T
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var Q = root.get_node("Quality"); Q.manual = true; Q.set_tier(int(OS.get_environment("T")))
	var p = m.player
	p.teleport(Vector3(3, 0.2, 30))
	var F = load("res://actors/character_fumi.gd")
	var n := Node3D.new(); n.set_script(F); m.add_child(n)
	n.global_position = Vector3(3.0, 0.2, 28.0)
	n.setup(1.12)
	for i in 20: await process_frame
	var top := -1e9
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = mi.global_transform * mi.get_aabb()
		top = maxf(top, ab.end.y)
	var head := Vector3(n.global_position.x, top - 0.14, n.global_position.z)
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 30; cam.current = true
	cam.global_position = head + Vector3(0, 0.02, 0.85)
	cam.look_at(head, Vector3.UP)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "_front.png")
	n.rotation.y += PI
	for i in 6: await process_frame
	cam.global_position = head + Vector3(0, 0.02, 0.85); cam.look_at(head, Vector3.UP)
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "_back.png")
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var s = mi.get_surface_override_material(i)
			if s == null: s = mi.mesh.surface_get_material(i)
			if s is StandardMaterial3D:
				var t = s.albedo_texture
				print("MAT ", s.resource_name, " tex=", (t.resource_path if t != null else "none"), " col=", s.albedo_color, " tr=", s.transparency, " vcol=", s.vertex_color_use_as_albedo, " shade=", s.shading_mode, " emis=", s.emission_enabled, " cull=", s.cull_mode, " billb=", s.billboard_mode)
	quit()
