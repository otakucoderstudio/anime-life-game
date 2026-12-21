# WHERE THE WALKABLE GROUND ENDS TO THE EAST, and what is already there for the East Town houses.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	print("EAST doors with et kinds:")
	var kinds := {}
	for d in m.doors:
		var k := String(d.get("kind", ""))
		if k.begins_with("et_") or String(d.get("label", "")).contains("east"):
			kinds[k] = int(kinds.get(k, 0)) + 1
			if int(kinds[k]) <= 2: print("EAST door kind=%s label=%s p=%s" % [k, String(d.get("label", "")), str(d.get("p"))])
	print("EAST et door kinds: %s" % str(kinds))
	var z := -18.0
	var last_ok := -999.0
	var first_gap := -999.0
	for x in range(200, 262, 2):
		var from := Vector3(float(x), 40.0, z)
		var q := PhysicsRayQueryParameters3D.create(from, Vector3(float(x), -20.0, z))
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			if first_gap < -900.0: first_gap = float(x)
		else:
			last_ok = float(x)
			if x % 10 == 0 or x > 230: print("EAST x=%d ground_y=%.2f collider=%s" % [x, hit["position"].y, String(hit["collider"].name) if hit.get("collider") != null else "?"])
	print("EAST last ground hit at x=%.0f, first gap at x=%.0f" % [last_ok, first_gap])
	quit(0)
