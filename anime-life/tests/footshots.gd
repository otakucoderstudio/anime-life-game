extends SceneTree
# before/after renders of the footprint fixes: /downloads/fp_<tag>_<name>.png
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "before"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [["prison", Vector3(-50.0, 20.0, 150.0), 0.0, -0.35], ["corp", Vector3(160.0, 30.0, -190.0), 180.0, 0.35], ["ferris", Vector3(286.0, 20.0, -125.0), 180.0, -0.2], ["airport", Vector3(320.0, 25.0, 85.0), 0.0, -0.25]]
	for s in shots:
		p.teleport(s[1]); p.yaw = deg_to_rad(s[2]); p.pitch = s[3]
		for i in 2: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/fp_%s_%s.png" % [tag, s[0]])
	quit()
