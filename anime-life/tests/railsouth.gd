extends SceneTree
# the hall has to open into the jog tunnel at its south end: the floor must be continuous, with no wall across it
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var p = root.find_child("Player", true, false)
	var space = p.get_world_3d().direct_space_state
	var floors := 0; var total := 0
	var z := -52.0
	while z <= -38.0:
		total += 1
		var q := PhysicsRayQueryParameters3D.create(Vector3(18.0, -4.6, z), Vector3(18.0, -9.0, z))
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty() and hit.position.y > -6.0: floors += 1
		z += 0.5
	# and no wall across the corridor: a ray along it must not stop inside the junction
	var along := PhysicsRayQueryParameters3D.create(Vector3(18.0, -4.0, -50.0), Vector3(18.0, -4.0, -44.0))
	var blocked: bool = not space.intersect_ray(along).is_empty()
	print("RS floor ", floors, "/", total, " wall across ", blocked)
	print("RS ", "PASS" if floors == total and not blocked else "FAIL")
	quit()
