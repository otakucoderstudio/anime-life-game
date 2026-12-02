extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var sp = m.player.get_world_3d().direct_space_state
	for L in [[0.0, 60.0, 70.0],[0.0, 140.0, 165.0],[-2.0,148.0,160.0],[2.0,148.0,160.0]]:
		var s := ""; var z: float = L[1]
		while z <= L[2]:
			var r = sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(L[0], 3.0, z), Vector3(L[0], -30.0, z)))
			s += "%.1f:%s " % [z, "none" if r.is_empty() else "%.2f" % r.position.y]; z += 1.0
		print("PROF x=", L[0], " ", s)
	quit()
