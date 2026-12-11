extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var ss := root.world_3d.direct_space_state
	# kiosk stairs: local frame origin (o.x, -4, o.z) yaw 90; walk lanes z +-0.6, x -1..4
	for k in [["S1k", Vector3(9.7, -4, -67.0)], ["S2k", Vector3(-8.3, -4, 18.5)]]:
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(90)), k[1])
		for z in [0.6, 0.0, -0.6]:
			var s := ""
			for xi in range(-10, 42, 3):
				var x: float = xi * 0.1
				var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(xf * Vector3(x, 5.5, z), xf * Vector3(x, -3, z)))
				s += "%.1f:%s " % [x, "NONE" if h.is_empty() else "%.2f" % (h.position.y - k[1].y)]
			print("SP ", k[0], " z=", z, " ", s)
	# underpass stairs: world x +-12, z 109 +- ; probe along x
	for xs in [[12.0, 1], [-12.0, -1]]:
		for dz in [-0.6, 0.0, 0.6]:
			var s := ""
			for i in range(-6, 60, 3):
				var x: float = xs[0] + xs[1] * (i * 0.1)
				var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 3, 109.0 + dz), Vector3(x, -6, 109.0 + dz)))
				s += "%.1f:%s " % [x, "NONE" if h.is_empty() else "%.2f" % h.position.y]
			print("SP UG ", xs[0], " dz=", dz, " ", s)
	quit()
