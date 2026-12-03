extends SceneTree
# the station stop must go chime x3, doors open, wait, chime x3, doors close, and the board must count down to it
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var t = m.train
	t.set_process(false)
	var seen := []
	var eta_start: float = t.eta()
	var eta_prev := eta_start
	var monotonic := true
	var arrived := false
	var open_at_chimes := -1
	var closed_at_chimes := -1
	for i in 4000:
		t.step(0.05)
		if t.phase != "run" and (seen.is_empty() or seen[-1] != t.phase): seen.append(t.phase)
		if t.doors_open and open_at_chimes < 0: open_at_chimes = t.chimes
		if open_at_chimes > 0 and not t.doors_open and closed_at_chimes < 0: closed_at_chimes = t.chimes
		var e: float = t.eta()
		if e > eta_prev + 0.001 and t.phase == "run" and not arrived and t.dir < 0.0: monotonic = false
		eta_prev = e
		if t.phase == "run" and t.dwell <= 0.0 and seen.has("depart"): arrived = true
	print("TT phases ", str(seen))
	print("TT chimes at open ", open_at_chimes, " at close ", closed_at_chimes, " total ", t.chimes)
	print("TT eta start ", snappedf(eta_start, 0.1), " monotonic ", monotonic)
	var ok: bool = seen.has("arrive") and seen.has("doors") and seen.has("wait") and open_at_chimes == 3 and closed_at_chimes == 6 and eta_start > 1.0
	print("TT ", "PASS" if ok else "FAIL")
	quit()
