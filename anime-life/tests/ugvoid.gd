extends SceneTree
# underpass stair, void shown as magenta (sky replaced). env OUT prefix
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	m.env.background_mode = Environment.BG_COLOR; m.env.background_color = Color(1, 0, 1)
	m.env.sky = null
	for n in m.find_children("*Sky*", "Node3D", true, false): n.visible = false
	if OS.get_environment("NOPED") != "": m.get_node("RailPed").visible = false
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.far = 600.0; cam.fov = 60
	m.player.set_physics_process(false)
	var shots := {"a": [Vector3(15.0, 12, 109.01), Vector3(15.0, 0, 109.0)], "b": [Vector3(15, 3, 101), Vector3(15, -1, 109.0)]}
	for k in shots:
		cam.global_position = shots[k][0]; cam.look_at(shots[k][1], Vector3.UP)
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + k + ".png")
	quit()
