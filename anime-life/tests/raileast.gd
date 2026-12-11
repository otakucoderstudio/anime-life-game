extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [["e_curveexit", Vector3(10, -4.9, 150), 90.0, 0.0], ["e_tunnel", Vector3(60, -4.9, 152.9), 270.0, 0.0], ["e_portal", Vector3(185, -4.9, 152.9), 270.0, 0.0], ["e_rampbot", Vector3(198, -4.9, 152.9), 270.0, 0.0],
		["e_rampup", Vector3(215, 0.1, 152.9), 90.0, -0.25], ["e_s3", Vector3(225, 0.1, 152.9), 270.0, -0.1], ["e_s3b", Vector3(250, 0.1, 150), 0.0, -0.1], ["e_grade", Vector3(300, 0.1, 152.9), 270.0, -0.1], ["e_top", Vector3(100, 0.1, 152.9), 0.0, -0.2]]
	for s in shots:
		p.teleport(s[1]); p.yaw = deg_to_rad(s[2]); p.pitch = s[3]
		for i in 40: await physics_frame
		print("SHOT ", s[0], " at ", p.global_position)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_%s.png" % s[0])
	quit()
