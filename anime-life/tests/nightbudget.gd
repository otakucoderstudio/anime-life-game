extends SceneTree
# Night draw budget at fixed spots (AL_HOUR=22 AL_HSEC=100000). Prints draws; compare with the day numbers from tests/budget.gd.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 5: await process_frame
	var spots := {"mid": Vector3(0, 0.1, -45), "avenue2": Vector3(0, 0.1, -95), "alley_x": Vector3(-35, 0.1, 56), "oldtown1": Vector3(-109.5, 0.1, 56), "oldtown2": Vector3(-100, 0.1, 100), "east": Vector3(240, 0.1, -100)}
	for k in spots:
		m.player.global_position = spots[k]; m.player.set_physics_process(true)
		for i in 6: await process_frame
		print("NIGHT %-9s draws=%d prims=%d" % [k, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()
