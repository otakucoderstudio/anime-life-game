extends SceneTree
# Fixed glass either side of the door bay must block; the centre bay must stay walkable.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var ok := true
	for x in [139.0, 141.0, 141.6, 142.0, 142.6, 146.0, 149.4, 149.9, 150.4, 151.5, 153.0, 157.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.4, -51.5), Vector3(x, 1.4, -47.5))
		q.collision_mask = 1
		var r: Dictionary = space.intersect_ray(q)
		var blocked := not r.is_empty()
		var want: bool = x < 142.22 or x > 149.78
		print("MG x%.1f blocked=%s %s" % [x, str(blocked), "OK" if blocked == want else "WRONG"])
		if blocked != want: ok = false
	# threshold grid: street to inside, height and collider at every 0.25 m
	for x in [144.0, 146.0, 148.0]:
		var line := ""
		var z := -44.0
		var prev := INF
		while z >= -53.0:
			var gq := PhysicsRayQueryParameters3D.create(Vector3(x, 4.0, z), Vector3(x, -4.0, z))
			gq.collision_mask = 1
			var gh: Dictionary = space.intersect_ray(gq)
			if gh.is_empty(): line += "z%.2f:GAP " % z
			else:
				var y: float = gh.position.y
				line += "z%.2f:%.3f[%s] " % [z, y, String(gh.collider.name)]
				if prev != INF and absf(y - prev) > 0.03: print("MG step x%.0f z%.2f %.3f -> %.3f" % [x, z, prev, y])
				prev = y
			z -= 0.25
		print("MG grid x%.0f " % x, line)
	# walk in through the door bay
	var p = m.player
	p.global_position = Vector3(146.0, 0.5, -46.5); p.set_physics_process(true)
	for i in 12: await physics_frame
	var t := 0.0
	while t < 4.0:
		p._h = Vector2(0.0, -2.6)
		await physics_frame
		t += 1.0 / 60.0
		if p.global_position.z < -52.0: break
	p._h = Vector2.ZERO
	print("MG walked in to z %.2f y %.2f" % [p.global_position.z, p.global_position.y])
	if p.global_position.z > -52.0: ok = false
	p.set_physics_process(false)
	var cam: Camera3D = p.cam; cam.top_level = true; cam.fov = 52.0; cam.current = true
	cam.global_position = Vector3(146.0, 1.5, -44.5)
	cam.look_at(Vector3(146.0, 1.1, -52.0), Vector3.UP)
	for i in 5: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/mall_glass_door.png")
	print("MG ", "PASS" if ok else "FAIL")
	quit()
