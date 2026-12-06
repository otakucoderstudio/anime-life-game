extends SceneTree
# Who is on the street at a given game hour. The clock is frozen, so each frame is one hour of the same day; the
# schedule tick runs in _physics_process and re-applies the walking set when the hour crosses a window edge.
# Run: AL_TIER=2 xvfb-run -a -s "-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/schedule.gd
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 14: await process_frame
	root.get_node("Quality").perf_overlay = false
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false)
	var tch = m.get_node_or_null("Touch")
	if tch != null: tch.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	# A: down the east pavement, just above head height. B: the whole street from over the road, so both pavements show.
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 70.0; cam.current = true
	var views := [["a", Vector3(9.6, 3.0, 10.0), Vector3(9.6, 1.0, -45.0)], ["b", Vector3(0.0, 9.0, -10.0), Vector3(0.0, 0.5, -60.0)]]
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null: print("NO Pedestrians NODE"); quit(1); return
	for h in [17.0, 13.0, 9.0, 23.0]:
		dn.hour = float(h); dn.apply()
		# A resident whose window closes walks to the end of his path before he is freed, so the test has to let the
		# clock run for that: time_scale 20 makes one frame 0.33 s of walking, and the loop stops as soon as the bodies
		# in the tree match the residents on shift. That wait is the point - it proves the leavers actually leave.
		Engine.time_scale = 20.0
		var settle := 0
		while ped.peds.size() != ped.slots().size() and settle < 600:
			await process_frame
			settle += 1
		Engine.time_scale = 1.0
		for k in 12: await process_frame
		var who := []
		for p in ped.peds: who.append(String(p.model).replace("res_", ""))
		print("HOUR %05.2f bodies=%d slots=%s settle=%d %s" % [float(h), ped.peds.size(), str(ped.slots()), settle, str(who)])
		for v in views:
			cam.global_position = v[1]; cam.look_at(v[2], Vector3.UP)
			for k in 8: await process_frame
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png("res://sched_%02d%s.png" % [int(h), String(v[0])])
	print("done")
	quit()
