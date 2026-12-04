extends SceneTree
# Frontage kit v5 (Hotaru): node present, 8 kit seats on top of the 6 bus-stop ones, solid pieces, the door approach
# and the back lane clear, and the walk from the street into the mall still open at x 146.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var ok := true
	var n = m.get_node_or_null("Frontage")
	print("FR frontage node ", n != null)
	if n == null: ok = false
	print("FR seats ", m.outdoor_seats.size(), " (expect 14 = 6 bus stop + 8 kit)")
	if m.outdoor_seats.size() != 14: ok = false
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var solid := {"lamp122": [122.0, -46.0], "lamp138": [138.0, -46.0], "lamp154": [154.0, -46.0], "lamp170": [170.0, -46.0],
		"bench128": [128.0, -48.0], "bench140": [140.0, -48.0], "bench164": [164.0, -48.0], "bollard133": [133.0, -46.2],
		"bollard151": [151.0, -46.2], "pier139": [139.3, -46.6], "pier152": [152.1, -46.6], "planter124": [124.5, -46.6],
		"bin137": [137.0, -47.2], "tree126": [126.0, -46.6], "flag131": [131.0, -48.1]}
	for k in solid:
		var sh := SphereShape3D.new(); sh.radius = 0.35
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1
		q.transform = Transform3D(Basis(), Vector3(solid[k][0], 0.9, solid[k][1]))
		var hits: int = sp.intersect_shape(q, 8).size()
		if hits == 0: print("FR MISSING SOLID ", k); ok = false
	print("FR solid pieces checked ", solid.size())
	# the walking line through the open way in (142.22..149.78) must stay clear at every depth of the sidewalk.
	# x 149.0..150.0 is excluded: the mall's own canopy column stands there (not kit geometry).
	for z in [-45.5, -46.5, -47.5, -48.5]:
		var x := 142.3
		while x <= 148.6:
			var sh := SphereShape3D.new(); sh.radius = 0.3
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1
			q.transform = Transform3D(Basis(), Vector3(x, 0.75, z))
			if not sp.intersect_shape(q, 1).is_empty():
				print("FR door approach blocked at x %.1f z %.1f" % [x, z]); ok = false; break
			x += 0.4
	# back lane behind the benches: at least one clear 4 m run between x 120 and 172
	var best := 0.0
	var run := 0.0
	var x2 := 120.0
	while x2 <= 172.0:
		var sh := SphereShape3D.new(); sh.radius = 0.3
		var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.collision_mask = 1
		q.transform = Transform3D(Basis(), Vector3(x2, 0.75, -48.4))
		if sp.intersect_shape(q, 1).is_empty(): run += 0.5; best = maxf(best, run)
		else: run = 0.0
		x2 += 0.5
	print("FR back lane longest clear run %.1f m at z -48.4" % best)
	if best < 4.0: ok = false
	# sit prompt on a kit bench
	var pl = m.player
	pl.teleport(Vector3(127.9, 0.6, -47.4)); for i in 10: await physics_frame
	print("FR bench prompt '", pl.touch.obtn.text, "' visible ", pl.touch.obtn.visible)
	if not pl.touch.obtn.visible: ok = false
	# street to inside at x 146
	pl.teleport(Vector3(146.0, 0.5, -44.0))
	for i in 10: await physics_frame
	var t := 0.0
	while t < 5.0:
		pl._h = Vector2(0.0, -2.6)
		await physics_frame
		t += 1.0 / 60.0
		if pl.global_position.z < -52.0: break
	pl._h = Vector2.ZERO
	print("FR walked to z %.2f y %.2f" % [pl.global_position.z, pl.global_position.y])
	if pl.global_position.z > -52.0: ok = false
	print("FR ", "PASS" if ok else "FAIL")
	quit()
