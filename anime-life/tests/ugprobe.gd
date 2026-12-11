extends SceneTree
# prints the top surface height every 0.1 m along z for several x across the Av5 underpass
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var sp = m.get_world_3d().direct_space_state
	for x in [0.0, 6.0, 11.0, 15.0, 19.0, 20.5, -15.0]:
		var line := ""; var last := -99.0
		for zi in range(1000, 1160, 1):
			var z := zi * 0.1
			var r = sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 6.0, z), Vector3(x, -8.0, z)))
			var y: float = snappedf(r.position.y, 0.01) if r else -99.0
			if absf(y - last) > 0.02: line += " z%.1f:%.2f" % [z, y]
			last = y
		print("UG x=", x, line)
	quit()
