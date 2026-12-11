extends SceneTree
# boat ramp on the west beach: own camera, HUD hidden, ramp hidden when HIDE is set so before and after match. env OUT prefix
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	for n in m.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	m.player.set_physics_process(false); m.player.set_process(false)
	m.player.cam.current = false
	if OS.get_environment("HIDE") != "":
		for n in m.find_children("WestBoatRamp*", "", true, false): (n as Node).visible = false
	var cam := Camera3D.new(); cam.fov = 62; cam.far = 2000.0; root.add_child(cam); cam.current = true
	var pre: String = OS.get_environment("OUT")
	cam.global_position = Vector3(-690, 4.5, -171); cam.look_at(Vector3(-690, 0.0, -191), Vector3.UP)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(pre + "land.png")
	cam.global_position = Vector3(-673, 3.0, -196); cam.look_at(Vector3(-690, -0.2, -188), Vector3.UP)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(pre + "side.png")
	quit()
