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
			var from := Vector3(x, y, ab.position.z - 0.35)
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, 1.6))
			if space.intersect_ray(q).is_empty():
				if x < span_start: span_start = x
				if x > span_end: span_end = x
			x += 0.002
		if span_end > span_start:
			print("SHOPOPEN   y %.2f open x %.4f..%.4f  width %.4f  centre %.4f" % [y, span_start, span_end, span_end - span_start, (span_start + span_end) * 0.5])
		else:
			print("SHOPOPEN   y %.2f no opening" % y)
	rootn.queue_free()
	body.queue_free()
	await process_frame
func _initialize() -> void:
	for f in ["/downloads/00-small_shop-b96f0865.glb", "/downloads/01-shop_floor-61297f77.glb", "/downloads/02-laundry-d01ab209.glb"]:
		await _measure(f)
	quit(0)
