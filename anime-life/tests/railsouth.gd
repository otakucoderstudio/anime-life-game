extends SceneTree
# the S1 hall's south end must be closed: walking south along the platform has to hit a wall, not open air
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var p = root.find_child("Player", true, false)
	var space = p.get_world_3d().direct_space_state
	var blocked := 0; var total := 0
	for x in [11.5, 13.0, 15.0, 17.0, 19.0, 21.0]:
		for y in [-4.8, -3.0, -1.5]:
			total += 1
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, y, -50.0), Vector3(x, y, -40.0))
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty(): blocked += 1
	print("RS end rays ", total, " blocked ", blocked)
	# stand on the platform looking at that end, for a picture of the fix
	p.teleport(Vector3(13.5, -3.8, -55.0))
	p.yaw = PI
	p.pitch = -0.05
	for i in 10: await process_frame
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	print("RS ", "PASS" if blocked == total else "FAIL")
	quit()
