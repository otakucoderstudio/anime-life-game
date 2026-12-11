extends SceneTree
func _initialize():
	var tag := OS.get_environment("TAG")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var cams := [["a", Vector3(3, 1.7, -30), 0.0, -0.08], ["b", Vector3(-35, 1.7, 56), -PI / 2.0, -0.08], ["c", Vector3(14, 1.7, 5), PI, -0.1]]
	for s in cams:
		p.teleport(s[1]); p.yaw = s[2]; p.pitch = s[3]
		for i in 8: await physics_frame
		for i in 10: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/nt_%s_%s.png" % [tag, s[0]])
	quit()
