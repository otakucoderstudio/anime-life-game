extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	m.player.teleport(Vector3(-16, 1.7, 100.0)); m.player.yaw = -PI / 2.0
	for i in 10: await process_frame
	var a := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	m.crossing.visible = false
	for i in 4: await process_frame
	print("XDRAW with=", a, " without=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
