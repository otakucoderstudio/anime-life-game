extends SceneTree
# desktop renders at the school door: /downloads/al_school_<n>.png
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [["closed", Vector3(39.2, 0.1, -107.5), 0.0, 0.05], ["open", Vector3(39.2, 0.1, -109.6), 0.0, 0.1]]
	for s in shots:
		p.teleport(s[1]); p.yaw = s[2]; p.pitch = s[3]
		for i in 70: await physics_frame
		if s[0] == "closed": for i in 40: await physics_frame
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_school_%s.png" % s[0])
	quit()
