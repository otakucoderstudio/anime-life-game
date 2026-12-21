# THE CLEAR BAND. For each z across the East Town frontage, is the seam at x=244.4 open at chest height, and what is the ground
# height at x=250.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var open: Array = []
	for zi in range(-108, -84):
		var z := float(zi)
		var q := PhysicsRayQueryParameters3D.create(Vector3(242.0, 1.1, z), Vector3(252.0, 1.1, z))
		var h: Dictionary = space.intersect_ray(q)
		var g := PhysicsRayQueryParameters3D.create(Vector3(250.0, 20.0, z), Vector3(250.0, -6.0, z))
		var gh: Dictionary = space.intersect_ray(g)
		var gy := -99.0
		if not gh.is_empty(): gy = gh["position"].y
		if h.is_empty() and absf(gy) < 0.5:
			open.append(int(z))
	print("BAND open z: %s" % str(open))
	quit(0)
