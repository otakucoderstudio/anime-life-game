# THE OPENING, MEASURED ON THE BYTES. Design says each tower room has a centred -Z opening 0.950 m wide by 1.550 m high.
# This loads each GLB straight from disk, builds a trimesh, and sweeps a ray along +z at a series of heights, so the opening
# is read as the span of x where nothing is hit - width from the mesh, not from the note.
extends SceneTree
func _measure(path: String) -> void:
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	var err := doc.append_from_file(path, st)
	if err != OK: print("SHOPOPEN %s load failed %d" % [path, err]); return
	var rootn: Node3D = doc.generate_scene(st) as Node3D
	root.add_child(rootn)
	var body := StaticBody3D.new(); body.collision_layer = 1; root.add_child(body)
	var ab := AABB(); var first := true
	for mi in rootn.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var cs := CollisionShape3D.new(); cs.shape = m.mesh.create_trimesh_shape(); cs.transform = m.global_transform
		body.add_child(cs)
		var b: AABB = m.global_transform * m.mesh.get_aabb()
		ab = b if first else ab.merge(b)
		first = false
	for i: int in 3: await physics_frame
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	print("SHOPOPEN %s bounds x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f" % [path.get_file(), ab.position.x, ab.end.x, ab.position.y, ab.end.y, ab.position.z, ab.end.z])
	for y: float in [0.30, 0.80, 1.20, 1.45, 1.60]:
		var span_start := 1e9
		var span_end := -1e9
		var x := ab.position.x
		while x <= ab.end.x:
			# FROM INSIDE OUT, so "open" means the ray passed the front wall rather than missed a wall that is not
			# there. A ray cast inward from outside cannot tell an opening from the end of the frontage.
			var from := Vector3(x, y, ab.position.z + 0.60)
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, -(ab.size.z + 1.2)))
			var h := space.intersect_ray(q)
			# OPEN MEANS THE RAY LEFT THE BUILDING. The front wall of these rooms sits inside the bounding box - measured
			# at z -3.38 on shop_floor and -2.37 on laundry, against bounds of -3.50 and -2.50 - so "the hit is beyond
			# the bounds" called the whole frontage open and reported a 3.374 m span that was not an opening at all.
			var passed := h.is_empty()
			if passed:
				if x < span_start: span_start = x
				if x > span_end: span_end = x
			x += 0.002
		if span_end > span_start:
			print("SHOPOPEN   y %.2f open x %.4f..%.4f  width %.4f  centre %.4f" % [y, span_start, span_end, span_end - span_start, (span_start + span_end) * 0.5])
		else:
			print("SHOPOPEN   y %.2f no opening" % y)
	# THE FRONT PROFILE. A span that runs to the bounds edge is not an opening; it is the wall not being where the
	# bounds say it is. This prints the first hit going outward at y 1.2 for a coarse grid of x, so a recessed wall and a
	# missing wall read differently.
	var prof := ""
	var xx := ab.position.x + 0.25
	while xx < ab.end.x:
		var f2 := Vector3(xx, 1.2, 0.0)
		var q2 := PhysicsRayQueryParameters3D.create(f2, f2 + Vector3(0, 0, -(ab.size.z + 1.0)))
		var h2 := space.intersect_ray(q2)
		prof += "%.2f:%s " % [xx, ("none" if h2.is_empty() else "%.2f" % (h2.position as Vector3).z)]
		xx += 0.5
	print("SHOPOPEN   front profile at y 1.2 (x:hit z) %s" % prof)
	rootn.queue_free()
	body.queue_free()
	await process_frame
func _initialize() -> void:
	for f in ["/downloads/00-small_shop-b96f0865.glb", "/downloads/01-shop_floor-61297f77.glb", "/downloads/02-laundry-d01ab209.glb"]:
		await _measure(f)
	quit(0)
