extends SceneTree
# desktop software renders of the rail PR1 pieces: /downloads/al_rail_<n>.png
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [["portal", Vector3(18, 0.1, -150), 0.0, 0.0], ["ramp", Vector3(18, 0.1, -125), 0.0, -0.25], ["tunnel", Vector3(18, -4.9, -100), 0.0, 0.0],
		["hall", Vector3(18, -4.9, -86), 0.0, 0.0], ["hallside", Vector3(18, -4.9, -60), 90.0, 0.0], ["alley", Vector3(7.5, 0.1, -72.4), -90.0, -0.35], ["stairtop", Vector3(10.0, 0.1, -72.4), -90.0, -0.5], ["stairdown", Vector3(11.8, 0.0, -72.4), -90.0, -0.3]]
	for s in shots:
		p.teleport(s[1]); p.yaw = deg_to_rad(s[2]); p.pitch = s[3]
		for i in 40: await physics_frame
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_rail_%s.png" % s[0])
	quit()
