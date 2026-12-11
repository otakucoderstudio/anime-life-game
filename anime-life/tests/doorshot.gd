extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var cams := [["s1", Vector3(13.5, -2.6, -67.2), PI / 2.0, -0.05], ["s2", Vector3(-4.5, -2.6, 18.3), PI / 2.0, -0.05]]
	for s in cams:
		p.teleport(s[1]); p.yaw = s[2]; p.pitch = s[3]
		for i in 6: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/door_%s.png" % s[0])
	quit()
