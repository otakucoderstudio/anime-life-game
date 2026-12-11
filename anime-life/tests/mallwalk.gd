extends SceneTree
# The mall body: the front wall blocks away from the canopy, the canopy frontage is open, the floor inside is at 0.40
# and the walkway in front stays at 0.35. Also checks the avenue walkway is not blocked by the building.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var fails := 0
	var probes := [
		["front wall west", Vector3(125.0, 1.5, -40.0), Vector3(125.0, 1.5, -60.0), "blocked", -49.2],
		["front wall east", Vector3(168.0, 1.5, -40.0), Vector3(168.0, 1.5, -60.0), "blocked", -49.2],
		["canopy way in", Vector3(148.0, 1.5, -40.0), Vector3(148.0, 1.5, -60.0), "open", 0.0],
		["walkway", Vector3(146.0, 10.0, -47.0), Vector3(146.0, -2.0, -47.0), "hit", 0.35],
		["floor inside", Vector3(146.0, 10.0, -62.0), Vector3(146.0, -2.0, -62.0), "hit", 0.40],
		["floor back", Vector3(146.0, 10.0, -88.0), Vector3(146.0, -2.0, -88.0), "hit", 0.40],
		["back wall", Vector3(146.0, 1.5, -110.0), Vector3(146.0, 1.5, -80.0), "blocked", -93.14],
	]
	for q in probes:
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(q[1], q[2]))
		var y: float = r.position.y if r else 0.0
		var z: float = r.position.z if r else 0.0
		var ok := false
		if q[3] == "blocked": ok = not r.is_empty() and absf(z - float(q[4])) < 1.2
		elif q[3] == "open": ok = r.is_empty() or z < -55.0
		else: ok = not r.is_empty() and absf(y - float(q[4])) < 0.08
		if not ok: fails += 1
		print("XX %-16s %s  hit=%s y%.2f z%.2f  %s" % [q[0], q[3], str(not r.is_empty()), y, z, "ok" if ok else "FAIL"])
	print("XX mallwalk %s" % ("PASS" if fails == 0 else "FAIL %d" % fails))
	quit()
