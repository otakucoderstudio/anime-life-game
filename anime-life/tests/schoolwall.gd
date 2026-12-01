extends SceneTree
# Renders inside the school corridor for the wall-hole check: /downloads/al_schoolwall_<tag>_<n>.png (TAG env)
func _initialize():
	var tag := OS.get_environment("TAG")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m); Input.action_press("ui_accept")
	for i in 5: await process_frame
	var dr = null
	for d in m.doors:
		if d.kind == "school": dr = d
	m.player.global_position = Vector3(dr.p[0], 0.1, dr.p[2])
	for i in 6: await physics_frame
	var org: Vector3 = m.interior.global_position
	print("SCHOOLWALL entered=", m.inside_kind, " org=", org)
	# positions in interior space (hx 1.6, hz 8): along the corridor, looking at the west and east walls
	var shots := [["a", Vector3(0, 0.1, -6.5), 0.0, 0.0], ["b", Vector3(0, 0.1, -2.0), -PI / 2.0, 0.0], ["c", Vector3(0, 0.1, -2.0), PI / 2.0, 0.0], ["d", Vector3(0, 0.1, 2.0), 0.0, 0.0], ["e", Vector3(0, 0.1, 2.0), PI, 0.0], ["f", Vector3(0, 0.1, 6.0), -PI / 2.0, 0.0], ["g", Vector3(0, 0.1, 6.0), PI / 2.0, 0.0]]
	for s in shots:
		m.player.teleport(org + s[1]); m.player.yaw = s[2]; m.player.pitch = s[3]
		for i in 20: await physics_frame
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_schoolwall_%s_%s.png" % [tag, s[0]])
	quit()
