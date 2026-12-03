extends SceneTree
# the slipway is walkable: head flush with the land, slope descends into the water, kerbs and gantry are solid
func _floor(m, p: Vector3, top := 5.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, top, 0), p + Vector3(0, -20, 0))
	var r: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if not r.is_empty() else -999.0
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var ok := true
	var head: float = _floor(m, Vector3(-690, 0, -189.0))
	print("RW head y ", snappedf(head, 0.01)); ok = ok and head > -0.6 and head < -0.1
	var mid: float = _floor(m, Vector3(-690, 0, -193.0))
	print("RW slope mid y ", snappedf(mid, 0.01)); ok = ok and mid < head - 0.2 and mid > -1.6
	var low: float = _floor(m, Vector3(-690, 0, -195.0))
	print("RW slope low y ", snappedf(low, 0.01)); ok = ok and low < mid - 0.2
	var gantry: float = _floor(m, Vector3(-690, 0, -186.7))
	print("RW gantry top y ", snappedf(gantry, 0.01)); ok = ok and gantry > 1.5
	var side: float = _floor(m, Vector3(-681.0, 0, -192.0))
	print("RW beside ramp y ", snappedf(side, 0.01)); ok = ok and side < -2.5
	var land: float = _floor(m, Vector3(-690, 0, -180.0))
	print("RW land behind y ", snappedf(land, 0.01)); ok = ok and land > -0.2 and land < 0.2
	print("RW ", "PASS" if ok else "FAIL")
	quit()
