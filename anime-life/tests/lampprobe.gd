extends SceneTree
# THE LONG EAST-WEST ROAD AT NOON, and what a frame costs there. One camera, one time of day, traffic left running: the same
# frame and the same measurement before and after a change to the lamp cull, so the only difference is the change.
# LAMPPROBE_TAG names the frames (before / after); LAMPPROBE_SECONDS sets the measurement window.
var m
func _initialize():
	var tag := OS.get_environment("LAMPPROBE_TAG")
	if tag == "": tag = "shot"
	var secs := float(OS.get_environment("LAMPPROBE_SECONDS"))
	if secs <= 0.0: secs = 3.0
	var hour := float(OS.get_environment("LAMPPROBE_HOUR"))
	if hour <= 0.0: hour = 13.0
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 30: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = hour; dn.apply()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	# avenue_2: z -100, x -112..112, 13 m wide. Stand on the centre line at x -100 and look east down it.
	var cam := Camera3D.new(); m.add_child(cam)
	cam.fov = 70.0
	cam.global_position = Vector3(-100.0, 1.65, -100.0)
	cam.look_at(Vector3(112.0, 1.65, -100.0), Vector3.UP)
	cam.current = true
	for i in 20: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/lamp_%s.png" % tag)
	# frame time over a window, traffic and pedestrians left running
	var t0 := Time.get_ticks_usec()
	var n := 0
	var worst := 0
	var last := t0
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < secs:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last); last = now
		n += 1
	var el := float(Time.get_ticks_usec() - t0) / 1000000.0
	var nl = m.night_lights
	# WHAT IS ACTUALLY THERE: every arc-lamp instance, its distance to the camera, and whether its node is drawn.
	var cam_pos: Vector3 = cam.global_position
	var near := []
	var nodes_on := 0; var nodes_total := 0
	for ch in nl.get_children():
		if not (ch is MultiMeshInstance3D): continue
		var mmi := ch as MultiMeshInstance3D
		nodes_total += 1
		if mmi.is_visible_in_tree(): nodes_on += 1
		var mm := mmi.multimesh
		for i in mm.instance_count:
			var o: Vector3 = (mmi.global_transform * mm.get_instance_transform(i)).origin
			near.append([cam_pos.distance_to(o), o, mmi.is_visible_in_tree(), mmi.visibility_range_end])
	near.sort_custom(func(a, b): return a[0] < b[0])
	print("LAMPNODES total=%d visible=%d" % [nodes_total, nodes_on])
	var vp := root.get_viewport()
	for i in mini(10, near.size()):
		var e: Array = near[i]
		var o: Vector3 = e[1]
		var sp: Vector2 = cam.unproject_position(o + Vector3(0.0, 5.0, 0.0))
		print("LAMPNODE d=%6.1f x=%7.1f z=%7.1f drawn=%s screen=(%.0f,%.0f) onscreen=%s" % [e[0], o.x, o.z, str(e[2]), sp.x, sp.y, str(Rect2(Vector2.ZERO, Vector2(vp.get_visible_rect().size)).has_point(sp))])
	print("LAMPCENSUS lamps=%d lanterns=%d cells=%d" % [nl.lamps, nl.lanterns, nl.get_child_count()])
	print("LAMPPROBE tag=%s frames=%d seconds=%.2f fps=%.1f worst_frame_ms=%.1f" % [tag, n, el, float(n) / el, float(worst) / 1000.0])
	quit()
