extends SceneTree
# n49 before/after renders: /downloads/n49_<tag>_<name>.png ; TAG env var picks the tag
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "before"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [["sj_l1", Vector3(9.5, -4.9, -20.0), -35.0, 0.45], ["sj_l2", Vector3(8.0, -4.9, -8.0), 0.0, 0.5], ["sj_r1", Vector3(17.0, -4.9, -40.0), 0.0, 0.5]]
	for s in shots:
		p.teleport(s[1]); p.yaw = deg_to_rad(s[2]); p.pitch = s[3]
		for i in 40: await physics_frame
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/n49_%s_%s.png" % [tag, s[0]])
	quit()
