extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	for s in [["a", Vector3(-8, 1.7, 8), PI, -0.12], ["b", Vector3(-16, 1.7, 22), -PI / 2.0 + 0.5, -0.12]]:
		p.teleport(s[1]); p.yaw = s[2]; p.pitch = s[3]
		for i in 8: await physics_frame
		for i in 10: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/s2side_%s_%s.png" % [OS.get_environment("TAG"), s[0]])
	var sp = p.get_world_3d().direct_space_state
	for x in [-11.0, -8.3]:
		var r = sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 5, 16.5), Vector3(x, -10, 16.5)))
		print("RAY ", x, " ", r.get("position", "none"))
	quit()
