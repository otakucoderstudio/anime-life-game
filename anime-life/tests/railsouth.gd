extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [["s_street", Vector3(0, 0.1, 5), 0.0, -0.2], ["s_hallN", Vector3(0, -4.9, 14), 180.0, 0.0], ["s_hall", Vector3(0, -4.9, 40), 0.0, 0.0], ["s_hallside", Vector3(-1, -4.9, 29), 270.0, 0.0],
		["s_rampbot", Vector3(0, -4.9, 49), 0.0, 0.0], ["s_ramptop", Vector3(0, 0.1, 60), 180.0, -0.3], ["s_grade", Vector3(0, 0.1, 75), 0.0, -0.1], ["s_cross", Vector3(0, 0.1, 90), 0.0, -0.15],
		["s_dip", Vector3(0, 0.1, 114), 0.0, -0.3], ["s_dipbot", Vector3(0, -4.9, 133), 0.0, 0.0], ["s_curve", Vector3(0, -4.9, 141), 0.0, 0.0], ["s_curve2", Vector3(8, -4.9, 152), 270.0, 0.0]]
	for s in shots:
		p.teleport(s[1]); p.yaw = deg_to_rad(s[2]); p.pitch = s[3]
		for i in 40: await physics_frame
		print("SHOT ", s[0], " at ", p.global_position)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_%s.png" % s[0])
	quit()
