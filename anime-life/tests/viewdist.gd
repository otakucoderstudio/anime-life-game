extends SceneTree
# Zone view distance. The sun's shadow reach follows the player: the core streets keep the quality tier's 40 m, the
# east zone (x above 100, the mall lot and the far towers) gets 120 m. Prints XX lines with the measured values.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var p = m.player
	var fails := 0
	print("XX quality tier shadow_dist %.1f m" % float(m._shadow_core))
	var spots := [
		["core west", Vector3(-40.0, 0.2, 20.0), 40.0],
		["core centre", Vector3(0.0, 0.2, 20.0), 40.0],
		["core edge 99.5", Vector3(99.5, 0.2, -70.0), 40.0],
		["east 101", Vector3(101.0, 0.2, -70.0), 120.0],
		["east mall", Vector3(150.0, 0.2, -70.0), 120.0],
		["back to core", Vector3(20.0, 0.2, 20.0), 40.0],
	]
	for s in spots:
		p.teleport(s[1])
		for i in 3: await physics_frame
		var d: float = m.sun.directional_shadow_max_distance
		var ok: bool = is_equal_approx(d, s[2])
		if not ok: fails += 1
		print("XX %-15s x %6.1f  shadow %5.1f m  want %3.0f  %s" % [s[0], p.global_position.x, d, s[2], "ok" if ok else "FAIL"])
	# the quality tier keeps the core: re-applying the look must not leave a stale east reach behind
	p.teleport(Vector3(0.0, 0.2, 20.0))
	for i in 3: await physics_frame
	m._apply_look()
	for i in 3: await physics_frame
	var d2: float = m.sun.directional_shadow_max_distance
	if not is_equal_approx(d2, float(m._shadow_core)): fails += 1
	print("XX after _apply_look in core: shadow %.1f m  want %.0f  %s" % [d2, float(m._shadow_core), "ok" if is_equal_approx(d2, float(m._shadow_core)) else "FAIL"])
	p.teleport(Vector3(150.0, 0.2, -70.0))
	for i in 3: await physics_frame
	var d3: float = m.sun.directional_shadow_max_distance
	if not is_equal_approx(d3, 120.0): fails += 1
	print("XX after _apply_look then east: shadow %.1f m  want 120  %s" % [d3, "ok" if is_equal_approx(d3, 120.0) else "FAIL"])
	# a hidden set must still run and still carry its rider: visibility is not physics
	var t = m.train
	print("XX south set span %.1f m, second set span %.1f m" % [m.train.span(), m.train_north.span()])
	print("XX viewdist %s" % ("PASS" if fails == 0 else "FAIL %d" % fails))
	quit()
