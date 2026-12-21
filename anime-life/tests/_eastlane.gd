# IS THERE A LANE TO THE EAST TOWN DOORS? Chest-height casts east at the z of the house doors, and the ground under it.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for z in [-96.0, -99.0, -92.0, -95.0, -88.0, -104.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(236.0, 1.1, z), Vector3(300.0, 1.1, z))
		var hit: Dictionary = space.intersect_ray(q)
		var line := "open to x=300"
		if not hit.is_empty(): line = "blocked at x=%.2f by %s" % [hit["position"].x, String(hit["collider"].name)]
		var gy := -99.0
		var g := PhysicsRayQueryParameters3D.create(Vector3(250.0, 30.0, z), Vector3(250.0, -10.0, z))
		var gh: Dictionary = space.intersect_ray(g)
		if not gh.is_empty(): gy = gh["position"].y
		print("LANE z=%.0f %s | ground at x=250 y=%.2f" % [z, line, gy])
	quit(0)
