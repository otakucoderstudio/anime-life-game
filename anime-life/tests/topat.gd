extends SceneTree
# top-down render at TX,TZ with height TH, writes OUT. env: TX TZ TH OUT
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	for g in m.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 0.0
		(g as GeometryInstance3D).visibility_range_begin = 0.0
	var tx := float(OS.get_environment("TX")); var tz := float(OS.get_environment("TZ")); var th := float(OS.get_environment("TH"))
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.far = 3000.0; cam.fov = 40
	cam.global_position = Vector3(tx, th, tz)
	cam.look_at(Vector3(tx, 0, tz), Vector3(0, 0, -1))
	m.player.set_physics_process(false)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
