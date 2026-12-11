extends SceneTree
# FRAME TIME AT A NAMED SPOT, so a draw-call change can be judged by the phone and not by the count. Same camera rules as
# the other probes: HUD hidden, player frozen, traffic and pedestrians left running. SPOTFRAME_SPOT, SPOTFRAME_HOUR,
# SPOTFRAME_SECONDS, SPOTFRAME_TAG. Prints the renderer's draws and prims beside the frame time in one line.
var SPOTS := {"spawn": Vector3(0, 0.1, 0), "alley_x": Vector3(-35, 0.1, 56), "alley_z": Vector3(-45, 0.1, 100), "alley_e": Vector3(35, 0.1, 150), "avenue2": Vector3(-100, 0.1, -100)}
func _initialize():
	var spot := OS.get_environment("SPOTFRAME_SPOT"); if spot == "": spot = "alley_z"
	var hour := float(OS.get_environment("SPOTFRAME_HOUR")); if hour <= 0.0: hour = 22.0
	var secs := float(OS.get_environment("SPOTFRAME_SECONDS")); if secs <= 0.0: secs = 3.0
	var tag := OS.get_environment("SPOTFRAME_TAG"); if tag == "": tag = "shot"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	var dn = m.daynight; dn.set_process(false); dn.set_physics_process(false); dn.hour = hour; dn.apply()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	m.player.global_position = SPOTS[spot]; m.player.set_physics_process(true)
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/spot_%s_%s.png" % [spot, tag])
	var rs := RenderingServer
	var draws: int = rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims: int = rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var t0 := Time.get_ticks_usec(); var n := 0; var worst := 0; var last := t0
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < secs:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last); last = now
		n += 1
	var el := float(Time.get_ticks_usec() - t0) / 1000000.0
	print("SPOTFRAME spot=%s hour=%.1f tag=%s draws=%d prims=%d frames=%d fps=%.1f worst_frame_ms=%.1f" % [spot, hour, tag, draws, prims, n, float(n) / el, float(worst) / 1000.0])
	quit()
