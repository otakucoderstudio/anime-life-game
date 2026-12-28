# TWO THINGS IN THE ROOM THAT SHOULD NOT BE: a large green shape on the right of the door view, and a black region
# low in the frame. Neither is named from a picture. Rays from the recorded inside camera (269.96, 0.6, -102.6)
# yaw PI answer what each one is, and the room's own origin and bounds are printed beside them.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var doors: Array = m.get("doors"); var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 6: await process_frame
	var cam_pos := Vector3(269.96, 0.6, -102.6)
	var room = m.get("interior")
	print("ROOMGREEN camera (%.2f, %.2f, %.2f) yaw PI  interior=%s  room org %s" % [cam_pos.x, cam_pos.y, cam_pos.z, str(room != null), str((room as Node3D).global_position) if room != null else "NONE"])
	if room != null:
		var rb: AABB = (room as Node3D).get_aabb() if (room as Node3D).has_method("get_aabb") else AABB()
		print("ROOMGREEN room aabb %s" % str(rb))
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	# fan across the door view: t is degrees around Y from straight ahead (+z), negative is to the right of the frame
	for t in [-40.0, -30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0, 40.0]:
		for pitch in [0.0, -15.0]:
			var d := Basis(Vector3.UP, deg_to_rad(t)) * Vector3(0.0, tan(deg_to_rad(pitch)), 1.0)
			d = d.normalized()
			var q := PhysicsRayQueryParameters3D.create(cam_pos, cam_pos + d * 8.0)
			q.collide_with_areas = false
			var r := sp.intersect_ray(q)
			if r.is_empty():
				print("ROOMGREEN t %+.0f pitch %+.0f -> NOTHING (ray leaves the room)" % [t, pitch])
			else:
				var hp: Vector3 = r.position
				print("ROOMGREEN t %+.0f pitch %+.0f -> %s at (%.3f, %.3f, %.3f) dist %.3f" % [t, pitch, String((r.collider as Node).name), hp.x, hp.y, hp.z, cam_pos.distance_to(hp)])
	# the black region low in the frame: 30 degrees down, straight ahead
	var dd := Vector3(0.0, -tan(deg_to_rad(30.0)), 1.0).normalized()
	var q2 := PhysicsRayQueryParameters3D.create(cam_pos, cam_pos + dd * 6.0)
	q2.collide_with_areas = false
	var r2 := sp.intersect_ray(q2)
	if r2.is_empty():
		print("ROOMGREEN down30 -> NOTHING: the floor is not there")
	else:
		var hp2: Vector3 = r2.position
		print("ROOMGREEN down30 -> %s at (%.3f, %.3f, %.3f) dist %.3f" % [String((r2.collider as Node).name), hp2.x, hp2.y, hp2.z, cam_pos.distance_to(hp2)])
	# what is standing near the camera on the right
	var near := 0
	for n in m.find_children("*", "Node3D", true, false):
		var n3 := n as Node3D
		if n3.global_position.distance_to(cam_pos) < 5.0:
			near += 1
			if near <= 18: print("ROOMGREEN near '%s' at (%.3f, %.3f, %.3f) dist %.3f" % [String(n3.name), n3.global_position.x, n3.global_position.y, n3.global_position.z, n3.global_position.distance_to(cam_pos)])
	print("ROOMGREEN near count %d" % near)
	quit()
