extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [["j_s1end", Vector3(18, -4.9, -52), 0.0, 0.0], ["j_seam", Vector3(18, -4.9, -46.9), 0.0, 0.0], ["j_arc1", Vector3(15.7, -4.9, -31.2), -17.0, 0.0], ["j_mid", Vector3(9, -4.9, -17.6), -35.0, 0.0],
		["j_arc2", Vector3(3.5, -4.9, -2.0), -17.0, 0.0], ["j_s2", Vector3(0.1, -4.9, 9.5), 0.0, 0.0], ["j_top", Vector3(15.7, 0.1, -31.2), 0.0, -0.3], ["j_top2", Vector3(3.5, 0.1, -2.0), 0.0, -0.3], ["j_top3", Vector3(9, 0.1, -17.6), 0.0, -0.3], ["c_top", Vector3(8, 0.1, 146), 0.0, -0.3], ["c_in", Vector3(2, -4.9, 141), 0.0, 0.0]]
	for s in shots:
		p.teleport(s[1]); p.yaw = deg_to_rad(s[2]); p.pitch = s[3]
		for i in 40: await physics_frame
		print("SHOT ", s[0], " at ", p.global_position)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_%s.png" % s[0])
	quit()
