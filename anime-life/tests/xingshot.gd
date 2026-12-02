extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var cams := [["road", Vector3(-16, 1.7, 100.0), -PI / 2.0, -0.05], ["track", Vector3(0.0, 1.7, 76.0), PI, -0.05], ["side", Vector3(-9, 1.7, 88), PI + 0.9, -0.05]]
	for st in ["open", "closed"]:
		m.crossing.set_crossing_closed(st == "closed")
		for s in cams:
			p.teleport(s[1]); p.yaw = s[2]; p.pitch = s[3]
			for i in 8: await physics_frame
			for i in 14: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/downloads/xing_%s_%s_%s.png" % [OS.get_environment("TAG"), st, s[0]])
	quit()
