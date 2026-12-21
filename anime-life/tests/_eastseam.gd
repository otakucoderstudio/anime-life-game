# WHAT STOPS THE BODY AT x=244.1. Rays at three heights across the seam at the lane's z, and the ground height either side.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for y in [0.15, 0.5, 1.1]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(242.0, y, -99.09), Vector3(250.0, y, -99.09))
		var h: Dictionary = space.intersect_ray(q)
		if h.is_empty(): print("SEAM y=%.2f open to x=250" % y)
		else: print("SEAM y=%.2f blocked at x=%.3f by %s" % [y, h["position"].x, String(h["collider"].name)])
	for x in [242.0, 243.0, 243.9, 244.1, 244.5, 245.0, 246.0]:
		var g := PhysicsRayQueryParameters3D.create(Vector3(x, 8.0, -99.09), Vector3(x, -6.0, -99.09))
		var gh: Dictionary = space.intersect_ray(g)
		print("SEAM ground x=%.1f -> %s" % [x, ("y=%.3f %s" % [gh["position"].y, String(gh["collider"].name)]) if not gh.is_empty() else "NOTHING"])
	quit(0)
