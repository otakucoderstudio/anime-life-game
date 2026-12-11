extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var ok := true
	var _ck := func(nm: String, v: bool): print("XX chk ", nm, " ", v); return v
	var t = m.train
	t.set_process(false); t.dir = -1.0; t.z = t.stop_z_for(-1.0); t._place()
	print("XX cars=", t.car_count(), " ebs=", t.eb_count(), " span=", t.span())
	ok = ok and _ck.call("ebs", t.eb_count() == 8) and _ck.call("cars4", t.car_count() == 4)
	# emergency brake from a carriage handle
	var eba: Dictionary = t._ebs[4]
	var ebp: Vector3 = (t._cars[int(eba.car)] as Node3D).to_global(eba.local)
	var ebh: Dictionary = t.nearest_eb(ebp, 3.0)
	print("XX nearest eb ", ebh)
	ok = ok and _ck.call("nearest", not ebh.is_empty() and int(ebh.car) == 2)
	t.pull_eb(int(ebh.index))
	var z0: float = t.z
	t.step(1.0)
	print("XX eb pulled: set eb=", t.eb, " any=", t.any_eb_pulled(), " moved=", absf(t.z - z0))
	ok = ok and _ck.call("ebheld", t.eb and t.any_eb_pulled() and absf(t.z - z0) < 0.001)
	t.reset_ebs()
	t.z = t.stop_z_for(t.dir) - 20.0
	t.dwell = 0.0
	t._armed = false
	t._place()
	var z1: float = t.z
	t.step(1.0)
	ok = ok and _ck.call("ebreset", not t.eb and absf(t.z - z1) > 0.001)
	# uncouple the rear car: it keeps its place and the set carries on
	var rear_pos: Vector3 = (t._cars[3] as Node3D).global_position
	var span0: float = t.span()
	var uc: bool = t.uncouple()
	print("XX uncouple() -> ", uc)
	print("XX uncoupled: cars=", t.car_count(), " span ", span0, " -> ", t.span(), " detached=", t.detached.size(), " gangway_open=", t.gangway_open)
	ok = ok and _ck.call("uncoupled", t.car_count() == 3 and t.detached.size() == 1 and absf(t.span() - (3 * 16.0 + 2 * 0.4)) < 0.01)
	ok = ok and _ck.call("kept", (t.detached[0] as Node3D).global_position.distance_to(rear_pos) < 0.01)
	ok = ok and _ck.call("sibling", (t.detached[0] as Node3D).get_parent() == t.get_parent())
	# couple it back
	# drive the shortened set back until its rear is next to the car left behind, then couple
	t.z = (rear_pos.z - 8.0 - 0.3) - t.span()
	t._place()
	print("XX couple probe: z=", t.z, " span=", t.span(), " rear_z=", t.z - t.dir * t.span(), " detached_z=", (t.detached[0] as Node3D).global_position.z)
	var cp: bool = t.couple()
	print("XX couple() -> ", cp)
	print("XX recoupled: cars=", t.car_count(), " detached=", t.detached.size(), " gangway_open=", t.gangway_open)
	ok = ok and _ck.call("coupled", t.car_count() == 4 and t.detached.is_empty() and not t.gangway_open)
	ok = ok and _ck.call("span", absf(t.span() - span0) < 0.01)
	# the cab panel carries both buttons
	var names := []
	for b in m.train_cab._btns: names.append(b.name)
	print("XX cab buttons ", names)
	ok = ok and _ck.call("buttons", names.has("uncouple") and names.has("couple"))
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
