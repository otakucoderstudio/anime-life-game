extends SceneTree
# What the shadow settings cost: mean frame time over 60 frames at one fixed camera, for each (atlas px, distance m).
# Draws turned out to be a useless instrument (the shadow pass adds casters, not draw calls), so this times the frames.
# Run with AL_TIER=2 AL_MOBILE=1; AL_HOUR=22 AL_HSEC=100000 for the night numbers. Desktop renderer, not a phone.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var Q = root.get_node("Quality"); Q.manual = true; Q.set_tier(2)
	var sun: DirectionalLight3D = m.sun
	m.player.teleport(Vector3(0, 0.1, 0)); m.player.yaw = 0.0
	for i in 20: await process_frame
	var combos := [[2048, 40.0], [1024, 30.0], [1024, 25.0]]
	for c in combos:
		RenderingServer.directional_shadow_atlas_set_size(int(c[0]), true)
		m._shadow_core = float(c[1])
		sun.directional_shadow_max_distance = float(c[1])
		for i in 10: await process_frame
		var t0 := Time.get_ticks_usec()
		for i in 40: await process_frame
		var ms := float(Time.get_ticks_usec() - t0) / 40000.0
		print("SM atlas=%d dist=%.0f frame_ms=%.2f" % [int(c[0]), float(c[1]), ms])
	quit()
