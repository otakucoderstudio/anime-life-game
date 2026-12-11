extends SceneTree
# aerial screenshot of the zones: env OUT (file), CX CZ H (camera centre and height, looks straight down)
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var cam := Camera3D.new(); cam.far = 3000.0; cam.current = true; root.add_child(cam)
	cam.global_position = Vector3(float(OS.get_environment("CX")), float(OS.get_environment("H")), float(OS.get_environment("CZ")))
	cam.rotation_degrees = Vector3(float(OS.get_environment("PITCH") if OS.get_environment("PITCH") != "" else "-90"), float(OS.get_environment("YAW") if OS.get_environment("YAW") != "" else "0"), 0)
	if OS.get_environment("HIDE") != "":
		for n in m.find_children(OS.get_environment("HIDE"), "", true, false): n.queue_free()
	m.far_field.visible = true
	for n in m.far_field.far_nodes: (n[0] as GeometryInstance3D).visibility_range_end = 0.0
	m.env.fog_enabled = false; m.env.background_color = Color(0.5, 0.6, 0.7); m.env.ambient_light_energy = 0.5
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
