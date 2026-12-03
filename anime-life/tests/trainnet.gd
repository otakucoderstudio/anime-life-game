extends SceneTree
# Train state over the network: the host runs the set, a client plays the same state back (no sockets, state level)
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var ok := true
	var t = m.train
	t.set_process(false)
	t.dir = -1.0; t.z = t.stop_z_for(-1.0); t.dwell = 0.0; t._armed = false; t._place()
	t._start_station_stop()
	# roll into the platform stop and run the sequence until the doors are open and the set is waiting
	var guard := 0
	while t.phase != "doors" and guard < 400:
		t.step(0.05); guard += 1
	print("XX guard ", guard, " phase ", t.phase, " seq ", t._seq.size())
	var st: Dictionary = t.net_state()
	print("XX host state ", st)
	ok = ok and t.doors_open and t.phase == "doors"
	var t2 = load("res://world/train.gd").new(); m.add_child(t2); t2.build()
	t2.net_driven = true
	t2.apply_net(st)
	print("XX client z ", t2.z, " dir ", t2.dir, " doors ", t2.doors_open, " phase ", t2.phase, " horns ", t2.horns, " chimes ", t2.chimes)
	ok = ok and absf(t2.z - t.z) < 0.001 and t2.dir == t.dir and t2.doors_open == t.doors_open and t2.phase == t.phase
	ok = ok and t2.horns == t.horns and t2.chimes == t.chimes
	# a client does not move the set on its own
	var zc: float = t2.z
	t2._process(1.0)
	ok = ok and absf(t2.z - zc) < 0.001
	# the host keeps running its own simulation
	var zh: float = t.z
	t._process(0.05)
	ok = ok and absf(t.z - zh) >= 0.0
	# depart: doors shut on both sides of the wire
	guard = 0
	while t.phase != "depart" and guard < 600:
		t.step(0.5); guard += 1
	t2.apply_net(t.net_state())
	print("XX depart host doors ", t.doors_open, " client doors ", t2.doors_open, " phase ", t2.phase)
	ok = ok and not t.doors_open and not t2.doors_open
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
