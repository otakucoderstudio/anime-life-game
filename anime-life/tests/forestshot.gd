extends SceneTree
# forest v2 on the west lot: one look over the block, one from inside it. HIDE=1 hides the patches so before and after match.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	for n in m.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	m.player.set_physics_process(false); m.player.set_process(false)
	m.player.cam.current = false
	if OS.get_environment("HIDE") != "":
		for n in m.find_children("WestForest*", "", true, false): (n as Node).visible = false
	var cam := Camera3D.new(); cam.fov = 65; cam.far = 2500.0; root.add_child(cam); cam.current = true
	var pre: String = OS.get_environment("OUT")
	cam.global_position = Vector3(-660, 95, 20); cam.look_at(Vector3(-655, 0, 300), Vector3.UP)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(pre + "over.png")
	cam.global_position = Vector3(-712, 4.0, 150); cam.look_at(Vector3(-706, 1.0, 230), Vector3.UP)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(pre + "inside.png")
	quit()
