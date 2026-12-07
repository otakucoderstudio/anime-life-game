extends SceneTree
# BASELINE COST of the room as it ships: draws, triangles, and same-box frame time at a pinned tier.
# Not a phone number. Same box, same scene, so the difference between before and after is real even if the absolute is not.
var m: Node

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	var pl = m.player
	var org: Vector3 = m.interior.global_position
	pl.teleport(org + Vector3(1.30, 0.41, 0.60)); pl.yaw = 180.0
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 62.0
	await process_frame
	cam.look_at_from_position(org + Vector3(0.75, 1.55, 2.35), org + Vector3(1.60, 1.30, -2.30), Vector3.UP)
	cam.current = true
	for i in 30: await process_frame
	var draws := 0; var prims := 0; var t0 := Time.get_ticks_usec()
	for i in 40:
		await process_frame
		draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims = maxi(prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	var ms := float(Time.get_ticks_usec() - t0) / 40000.0
	var q = m.get_node_or_null("Quality")
	print("BASE tier=%s int_shadows=%s draws=%d prims=%d frame_ms=%.2f fps=%.1f" % [str(q.tier) if q != null else "?", str(q.cfg().int_shadows) if q != null else "?", draws, prims, ms, 1000.0 / ms])
	quit()
