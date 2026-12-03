extends SceneTree
# looking along the bore from inside the west tunnel: collision-only change, so this must look the same before and after
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	for n in m.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	m.player.set_physics_process(false); m.player.set_process(false)
	m.player.cam.current = false
	var cam := Camera3D.new(); cam.fov = 70; cam.far = 1200.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(-536, 1.7, 235); cam.look_at(Vector3(-380, 1.4, 235), Vector3.UP)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
