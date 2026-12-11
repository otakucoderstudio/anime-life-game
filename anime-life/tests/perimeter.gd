extends SceneTree
# Walks a player-sized capsule into each map edge; it must stop at the wall instead of dropping.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var sp = m.get_world_3d().direct_space_state
	var ok := true
	for c in [[Vector3(0, 1, -150), Vector3(0, 1, -230)], [Vector3(0, 1, 200), Vector3(0, 1, 300)], [Vector3(400, 1, 0), Vector3(500, 1, 0)], [Vector3(-300, 1, 0), Vector3(-400, 1, 0)], [Vector3(-84, 1, -150), Vector3(-84, 1, -230)]]:
		var r = sp.intersect_ray(PhysicsRayQueryParameters3D.create(c[0], c[1]))
		print("PERIM ", c[1], " ", "blocked at " + str(r.position) if r else "OPEN")
		if not r: ok = false
		elif absf(r.position.x) > 460.0 or r.position.z < -195.0 or r.position.z > 266.0: ok = false
	print("PERIM ", "PASS" if ok else "FAIL")
	quit()
