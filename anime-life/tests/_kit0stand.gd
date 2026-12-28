# THE THREE QUESTIONS: does the room present a floor at the sill, is the headroom real, and does the doorway open INTO the
# room or onto the room's own front wall. The floor ray starts at 2.0 this time, not 4.0 - from 4.0 it caught the upper
# slab and answered about the first floor instead of the ground one.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var spec: Dictionary = m.interior_specs["et_house_1_int"]
	var it = load("res://world/interior.gd").new()
	m.add_child(it)
	it.position = Vector3(268.4200, 0.2601, -97.6950)
	var ok: bool = it.build("et_house_1_int", spec, m.colliders)
	print("STAND build %s" % str(ok))
	await process_frame
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for probe in [Vector2(269.96, -99.60), Vector2(269.96, -100.40), Vector2(269.96, -101.20), Vector2(268.50, -100.40)]:
		var f := Vector3(probe.x, 2.0, probe.y)
		var h: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(f, f + Vector3(0, -2.0, 0)))
		var c := Vector3(probe.x, 0.60, probe.y)
		var h2: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3(0, 4.0, 0)))
		print("STAND at (%.2f, %.2f): ground %s | ceiling %s" % [probe.x, probe.y,
			("y %.4f" % float(h.get("position", Vector3.ZERO).y)) if not h.is_empty() else "NOTHING",
			("y %.4f" % float(h2.get("position", Vector3.ZERO).y)) if not h2.is_empty() else "NOTHING"])
	# THE DOORWAY LINE. From the street side into the room, at the door centre and at the sill's height plus 0.6.
	for y in [0.90, 1.40]:
		var o := Vector3(269.9600, y, -99.00)
		var h3: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3(0, 0, -3.0)))
		print("STAND doorway -z at y %.2f: %s" % [y, ("z %.4f (%s)" % [float(h3.get("position", Vector3.ZERO).z), str(h3.get("collider", null))]) if not h3.is_empty() else "NOTHING for 3.0 m"])
	quit()
