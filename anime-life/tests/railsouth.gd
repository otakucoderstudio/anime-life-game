extends SceneTree
# The S1 hall must open into the jog tunnel at its south end and nowhere else: the floor is continuous along the
# corridor, and the part of the hall's south edge that is not the jog bore must be a wall (it was an open pit).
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
	var along := PhysicsRayQueryParameters3D.create(Vector3(18.0, -4.0, -50.0), Vector3(18.0, -4.0, -44.0))
	var corridor_open: bool = space.intersect_ray(along).is_empty()
	var open := []; var closed := []
	for x in [11.5, 13.0, 14.5, 15.5, 17.0, 19.0]:
		var r := PhysicsRayQueryParameters3D.create(Vector3(x, -3.0, -50.0), Vector3(x, -3.0, -45.0))
		var hh: Dictionary = space.intersect_ray(r)
		if hh.is_empty():
			open.append(x)
		else:
			closed.append(x)
	print("RS floor ", floors, "/", total, " corridor open ", corridor_open)
	print("RS south edge open at x ", str(open), " walled at x ", str(closed))
	var ok: bool = floors == total and corridor_open and open == [17.0, 19.0] and closed == [11.5, 13.0, 14.5, 15.5]
	print("RS ", "PASS" if ok else "FAIL")
	quit()
