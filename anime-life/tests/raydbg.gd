extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await physics_frame
	var sp = root.get_world_3d().direct_space_state
	for z in [-130, -127, -122, -115, -110, -104, -100, -90, -70]:
		var hits := []
		var from := Vector3(18, 8, z)
		for k in 6:
			var q := PhysicsRayQueryParameters3D.create(from, Vector3(18, -9, z))
			var r = sp.intersect_ray(q)
			if r.is_empty(): break
			hits.append(snapped(r.position.y, 0.01)); from = r.position - Vector3(0, 0.01, 0)
		print("RAY z=", z, " hits=", hits)
	quit()
