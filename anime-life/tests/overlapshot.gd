extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var c := Camera3D.new(); root.add_child(c); c.current = true; c.fov = 70
	c.global_position = Vector3(8, 10, -66); c.look_at(Vector3(-14, 5, -83))
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
