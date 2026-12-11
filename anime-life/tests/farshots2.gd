extends SceneTree
# desktop software renders for review: res/tests/shots.gd, writes /tmp/al_*.png
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	var cam: Camera3D = m.player.cam
	var views := {
		"far_oldtown": [Vector3(-60, 14, 40), Vector3(-30, 3, 80)],
		"far_oldtown_street": [Vector3(-98, 2.0, 44), Vector3(-98, 3, 90)],
		"far_corp": [Vector3(100, 40, -170), Vector3(170, 40, -100)],
		"far_informal": [Vector3(-170, 25, -120), Vector3(-230, 2, -60)],
	}
	for k in views:
		cam.top_level = true
		cam.global_position = views[k][0]
		cam.look_at(views[k][1], Vector3(0, 1, 0) if k != "far_top" else Vector3(0, 0, -1))
		for n in m.get_children():
			if n is DirectionalLight3D: n.light_energy = 0.0 if k == "far_top" else 0.6
			if n is WorldEnvironment: n.environment.ambient_light_energy = 0.9 if k == "far_top" else 0.45; n.environment.fog_enabled = false
		if k == "far_top": cam.fov = 40
		else: cam.fov = 60
		m.player.set_physics_process(false)
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_%s.png" % k)
	quit()
