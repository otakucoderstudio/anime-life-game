extends SceneTree
# desktop software renders for review: res/tests/shots.gd, writes /tmp/al_*.png
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	var cam: Camera3D = m.player.cam
	var views := {
		"top": [Vector3(0, 170, -55), Vector3(0, 0, -55.01)],
		"street": [Vector3(0, 4, 14), Vector3(0, 2, -60)],
		"low": [Vector3(-3, 2.2, -8), Vector3(6, 2, -30)],
	}
	for k in views:
		cam.top_level = true
		cam.global_position = views[k][0]
		cam.look_at(views[k][1], Vector3(0, 1, 0) if k != "top" else Vector3(0, 0, -1))
		if k == "top": cam.fov = 40
		else: cam.fov = 60
		m.player.set_physics_process(false)
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/al_%s.png" % k)
	quit()
