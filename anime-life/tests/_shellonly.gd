extends SceneTree
# What is in et_house_1_sand_shed_v2: envelope only, or envelope plus an attached shed? Hide the room and look at the shell.
var m: Node
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	var sun: DirectionalLight3D = m.sun
	var d := -sun.global_transform.basis.z
	print("SUNROT %s TRAVEL (%.4f, %.4f, %.4f) ENERGY %.3f COLOR %s" % [str(sun.rotation_degrees), d.x, d.y, d.z, sun.light_energy, str(sun.light_color)])
	print("AMBIENT %s E %.3f BG %s" % [str(m.env.ambient_light_color), m.env.ambient_light_energy, str(m.env.background_color)])
	print("DAYNIGHT hour %.3f daylight %.3f" % [float(m.daynight.hour), float(m.daynight.daylight)])
	var sh := 0
	for n in _all(m.interior):
		if n is MeshInstance3D and n.mesh:
			for si in n.mesh.get_surface_count():
				var mat = n.mesh.surface_get_material(si)
				if mat is ShaderMaterial and sh < 1:
					sh += 1
					print("MAT %s s%d shader %s" % [str(n.name), si, str(mat.shader.resource_path)])
					for k in ["sun_dir", "key_energy", "key_color", "sky_color", "ground_color", "well_min", "well_max"]:
						print("   %s = %s" % [k, str(mat.get_shader_parameter(k))])
	# hide the room, keep the shell
	for n in _all(m.interior):
		if n is MeshInstance3D and str(n.name) == "et_house_1_int": n.visible = false
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 60.0
	cam.position = Vector3(291.5, 7.5, 589.0); cam.look_at(Vector3(300.0, 3.0, 600.0)); cam.current = true
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/al_h1_shellonly_nw.png")
	print("SAVED nw")
	cam.position = Vector3(310.5, 6.0, 594.0); cam.look_at(Vector3(300.0, 3.0, 600.0))
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/al_h1_shellonly_e.png")
	print("SAVED e")
	quit()
func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children(): out.append_array(_all(c))
	return out
