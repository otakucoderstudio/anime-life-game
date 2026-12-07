extends SceneTree
# FRAME: the level-1 strip at its west edge, where the player used to walk off. Camera looks west along the strip.
func _initialize():
	var pre: String = OS.get_environment("OUT"); if pre == "": pre = "/downloads/balcony"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 40: await physics_frame
	var org: Vector3 = m.interior.global_position
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 62.0; cam.current = true
	cam.global_position = org + Vector3(1.90, 4.55, -3.05)
	cam.look_at(org + Vector3(-2.80, 3.30, -4.60), Vector3.UP)
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(pre + "_west.png")
	cam.global_position = org + Vector3(-1.60, 4.75, -2.70)
	cam.look_at(org + Vector3(-2.60, 3.35, -5.60), Vector3.UP)
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(pre + "_along.png")
	quit()
