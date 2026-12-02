extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [["p_street", Vector3(24, 0.4, 109), 270.0, -0.2], ["p_stairtop", Vector3(18.0, 0.4, 109), 270.0, -0.4], ["p_stairmid", Vector3(15.0, -1.2, 109), 270.0, -0.3], ["p_tunnel", Vector3(8, -2.6, 109), 270.0, 0.0],
		["p_tunnel2", Vector3(-6, -2.6, 109), 90.0, 0.0], ["p_westtop", Vector3(-24, 0.4, 109), 90.0, -0.2], ["p_cross", Vector3(0, 0.4, 115), 180.0, -0.25], ["p_fill", Vector3(280, 0.1, 152.9), 270.0, -0.1]]
	for s in shots:
		p.teleport(s[1]); p.yaw = deg_to_rad(s[2]); p.pitch = s[3]
		for i in 40: await physics_frame
		print("SHOT ", s[0], " at ", p.global_position)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_%s.png" % s[0])
	quit()
