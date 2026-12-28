# WITH THE SHELL SKIPPED, DOES THE ROOM ITSELF CARRY COLLISION? Count the shapes, print the room's own bounds, and cast
# at points that are unambiguously inside it.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var spec: Dictionary = (m.interior_specs["et_house_1_int"] as Dictionary).duplicate()
	spec["shell_present"] = true
	spec["room_lift"] = 0.2400
	var it = load("res://world/interior.gd").new()
	m.add_child(it)
	it.position = Vector3(268.4200, 0.0, -97.6950)
	var ok: bool = it.build("et_house_1_int", spec, m.colliders)
	print("P2 build %s" % str(ok))
	await process_frame
	var shapes := 0
	var lo := Vector3(1e9,1e9,1e9); var hi := Vector3(-1e9,-1e9,-1e9)
	for n in it.find_children("*", "CollisionShape3D", true, false):
		shapes += 1
	for node in it.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null: continue
		var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
		lo = lo.min(ab.position); hi = hi.max(ab.position + ab.size)
	print("P2 shapes %d  bounds x %.4f..%.4f y %.4f..%.4f z %.4f..%.4f" % [shapes, lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for pt in [Vector2(269.96,-100.40), Vector2(268.50,-100.40), Vector2(267.50,-99.50), Vector2(269.00,-98.50)]:
		var f := Vector3(pt.x, 1.90, pt.y)
		var h: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(f, f + Vector3(0, -1.9, 0)))
		print("P2 (%.2f,%.2f): %s" % [pt.x, pt.y, ("y %.4f %s" % [float(h.get("position", Vector3.ZERO).y), str(h.get("collider", null))]) if not h.is_empty() else "NOTHING"])
	quit()
