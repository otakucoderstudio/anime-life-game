extends SceneTree
# desktop software renders of the home v3 ground and upper floor: /tmp/al_home_ground.png, /tmp/al_home_upper.png
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	var dr = null
	for d in m.doors:
		if d.kind == "home": dr = d
	m.player.global_position = Vector3(dr.p[0], 0.1, dr.p[2])
	for i in 4: await physics_frame
	var it = m.interior; var org: Vector3 = it.global_position
	m.player.set_physics_process(false)
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.fov = 60
	for up in [false, true]:
		it._set_upstairs(up)
		var y := 2.84 if up else 0.0
		m.player.global_position = org + Vector3(0, y + 0.1, -2.3)
		cam.global_position = org + Vector3(0.0, y + 9.0, -9.0)
		cam.look_at(org + Vector3(0, y, 0.3), Vector3.UP)
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/al_home_%s.png" % ("upper" if up else "ground"))
	quit()
