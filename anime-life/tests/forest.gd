extends SceneTree
# forest v2: patches cover the lot, ground and trunks are solid, the road corridor stays clear
func _floor(m, p: Vector3, top := 8.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, top, 0), p + Vector3(0, -20, 0))
	var r: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if not r.is_empty() else -999.0
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var ok := true
	var spots := [["corner_w", Vector3(-739, 0, 101.0)], ["corner_e", Vector3(-569, 0, 101.0)], ["corner_s", Vector3(-739, 0, 459.0)], ["corner_se", Vector3(-569, 0, 459.0)]]
	for s in spots:
		var f: float = _floor(m, s[1])
		print("FR ", s[0], " ground y ", snappedf(f, 0.01))
		ok = ok and f > -0.5 and f < 1.2
	# the road corridor must be free: ray along z at the road centre, chest height
	var hit: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-641, 1.2, 110), Vector3(-641, 1.2, 470)))
	print("FR road corridor clear ", hit.is_empty())
	ok = ok and hit.is_empty()
	# a patch edge outside the lot must be empty ground, not forest
	var none: float = _floor(m, Vector3(-560, 0, 250))
	print("FR outside lot y ", snappedf(none, 0.01))
	ok = ok and none < 0.6
	var tree_hits := 0
	for i in 9:
		var x: float = -700.0 + float(i % 3) * 10.0
		var z: float = 240.0 + float(int(i / 3)) * 10.0
		var h2: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.2, z), Vector3(x + 4.0, 1.2, z)))
		if not h2.is_empty(): tree_hits += 1
	print("FR trunk hits of 9 ", tree_hits)
	ok = ok and tree_hits >= 1   # rays slip between trunks: 40 conifers on a 60 m patch leaves plenty of gaps
	print("FR ", "PASS" if ok else "FAIL")
	quit()
