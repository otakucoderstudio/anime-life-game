# CAN THE PLAYER WALK EAST OFF THE END OF THE ROAD? Horizontal rays at chest height across the seam, and the ground under the
# far side, at three lanes.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for z in [-18.0, -40.0, -60.0]:
		var from := Vector3(236.0, 1.1, z)
		var q := PhysicsRayQueryParameters3D.create(from, Vector3(300.0, 1.1, z))
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			print("EASTWALK z=%.0f: nothing blocks from x=236 to 300" % z)
		else:
			print("EASTWALK z=%.0f: blocked at x=%.2f by %s" % [z, hit["position"].x, String(hit["collider"].name) if hit.get("collider") != null else "?"])
	for x in [244.0, 246.0, 250.0, 256.0, 262.0]:
		var g := PhysicsRayQueryParameters3D.create(Vector3(x, 30.0, -18.0), Vector3(x, -10.0, -18.0))
		var gh: Dictionary = space.intersect_ray(g)
		print("EASTWALK ground at x=%.0f -> %s" % [x, ("y=%.2f %s" % [gh["position"].y, String(gh["collider"].name)]) if not gh.is_empty() else "NOTHING"])
	# a door trigger near the east town houses: is it inside a door's radius from a spot a player can stand?
	var near := 0
	for d in m.doors:
		var k := String(d.get("kind", ""))
		if not k.begins_with("et_"): continue
		var p := Vector3(float(d.p[0]), 0.0, float(d.p[2]))
		var g2 := PhysicsRayQueryParameters3D.create(Vector3(p.x, 20.0, p.z + 2.0), Vector3(p.x, -10.0, p.z + 2.0))
		var h2: Dictionary = space.intersect_ray(g2)
		if not h2.is_empty(): near += 1
	print("EASTWALK et doors with ground in front: %d" % near)
	quit(0)
