extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(90)), Vector3(9.7, -4.0, -67.0))
	var sp = m.get_world_3d().direct_space_state
	for z in [-0.6, 0.0, 0.6]:
		for y in [2.7, 3.3, 3.9]:
			var a: Vector3 = xf * Vector3(2.0, y, z); var b: Vector3 = xf * Vector3(4.5, y, z)
			var q := PhysicsRayQueryParameters3D.create(a, b); var r = sp.intersect_ray(q)
			print("LP z=", z, " y=", y, " hit=", (xf.affine_inverse() * r.position) if r else "none", " ", r.collider.get_path() if r else "")
	quit()
