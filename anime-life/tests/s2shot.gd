extends SceneTree
func _initialize():
	var tag := OS.get_environment("TAG")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [["a", Vector3(-14, 1.7, 26), 0.0, -0.1, PI * 0.0 + PI / 2.0 * -1.0], ["b", Vector3(-4, 1.7, 14), 0.0, -0.15, PI]]
	# yaw: 0 faces -Z, PI faces +Z, +yaw turns left (toward -x)
	var cams := [["a", Vector3(-15, 1.7, 22), -PI / 2.0, -0.12], ["b", Vector3(-12, 1.7, 12), PI + 0.5, -0.12]]
	for s in cams:
		p.teleport(s[1]); p.yaw = s[2]; p.pitch = s[3]
		for i in 6: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/s2_%s_%s.png" % [tag, s[0]])
	quit()
