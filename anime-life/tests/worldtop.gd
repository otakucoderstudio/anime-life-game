extends SceneTree
# desktop software render, top-down whole world: /downloads/al_world_top_conn.png
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	for g in m.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 0.0
		(g as GeometryInstance3D).visibility_range_begin = 0.0
		if (g as GeometryInstance3D).visibility_range_begin_margin != 0.0: pass
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.far = 3000.0; cam.fov = 40
	cam.global_position = Vector3(55, 800, -5)
	cam.look_at(Vector3(55, 0, -5), Vector3(0, 0, -1))
	for n in m.get_children():
		if n is DirectionalLight3D: n.light_energy = 0.0
		if n is WorldEnvironment: n.environment.ambient_light_energy = 1.0; n.environment.fog_enabled = false
	m.player.set_physics_process(false)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/al_world_top_conn.png")
	quit()
