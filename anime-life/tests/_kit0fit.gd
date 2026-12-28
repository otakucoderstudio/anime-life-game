# DOES KIT 0'S ROOM FIT WHERE THE SHELL'S DOORWAY IS? Build the room at the transform the numbers give, then measure the
# floor it presents, the ceiling above it and the headroom, at the point the shell's doorway opens onto. Nothing is cut,
# nothing is moved in the district: this is a room built in a test scene and asked three questions.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	var kind := "et_house_1_int"
	var spec: Dictionary = m.interior_specs[kind]
	var it = load("res://world/interior.gd").new()
	m.add_child(it)
	it.position = Vector3(268.4200, 0.2400, -97.6950)
	var ok: bool = it.build(kind, spec, m.colliders)
	print("KIT0FIT build %s at %s" % [str(ok), str(it.global_position)])
	await process_frame
	var lo := Vector3(1e9, 1e9, 1e9); var hi := Vector3(-1e9, -1e9, -1e9); var n := 0
	for node in it.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null: continue
		var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
		lo = lo.min(ab.position); hi = hi.max(ab.position + ab.size); n += 1
	print("KIT0FIT %d meshes, world bounds x %.4f..%.4f  y %.4f..%.4f  z %.4f..%.4f" % [n, lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	# the doorway line: x 269.9600, the reveal's inner face at z -99.9620, just inside the room
	for probe in [Vector2(269.96, -99.60), Vector2(269.96, -100.40), Vector2(268.50, -100.40), Vector2(271.40, -100.40)]:
		var top := Vector3(probe.x, 4.0, probe.y)
		var q := PhysicsRayQueryParameters3D.create(top, top + Vector3(0, -4.0, 0))
		var h: Dictionary = sp.intersect_ray(q)
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(probe.x, 0.60, probe.y), Vector3(probe.x, 0.60, probe.y) + Vector3(0, 4.0, 0))
		var h2: Dictionary = sp.intersect_ray(q2)
		print("KIT0FIT at (%.2f, %.2f): floor %s | headroom to %s" % [probe.x, probe.y,
			("y %.4f" % float(h.get("position", Vector3.ZERO).y)) if not h.is_empty() else "NOTHING",
			("y %.4f" % float(h2.get("position", Vector3.ZERO).y)) if not h2.is_empty() else "NOTHING"])
	quit()
