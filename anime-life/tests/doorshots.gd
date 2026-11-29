extends SceneTree
# desktop software renders of door leaves open: standing at the door of each type, writes /tmp/al_door_*.png
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.fov = 60
	m.player.set_physics_process(false)
	var spots := {"cafe": [9.72, -14.0, 1], "konbini": [-9.72, -18.0, -1], "library": [-9.72, -46.0, -1], "apt_a": [-9.72, -58.0, -1], "super": [9.72, -40.0, 1]}
	for k in spots:
		var s = spots[k]
		m.player.global_position = Vector3(s[0] - s[2] * 0.6, 0.1, s[1] + 1.0)
		cam.global_position = Vector3(s[0] - s[2] * 3.0, 1.7, s[1] + 3.5)
		cam.look_at(Vector3(s[0] + s[2] * 3.0, 1.2, s[1]), Vector3.UP)
		for i in 40: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/al_door_%s.png" % k)
	quit()
