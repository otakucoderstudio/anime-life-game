extends SceneTree
# Marwan's stop sequence: arrive, chime once, doors open, dwell 90 s, horn three times, doors close, depart.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var t = m.train
	t.set_process(false)
	var seen := []
	var eta_start: float = t.eta()
	var eta_prev := eta_start
	var monotonic := true
	var chime_at_open := -1
	var horns_at_close := -1
	var sim := 0.0
	var t_doors := -1.0
	var t_horn := -1.0
	var eta_at_doors := -1.0
	var eta_at_horn := -1.0
	for i in 6000:
		t.step(0.05)
		sim += 0.05
		if t.phase != "run" and (seen.is_empty() or seen[-1] != t.phase): seen.append(t.phase)
		if t.doors_open and chime_at_open < 0:
			chime_at_open = t.chimes
			t_doors = sim
			eta_at_doors = t.eta()
		if t.doors_open and t.horns == 0:
			pass
		if t.horns > 0 and t_horn < 0:
			t_horn = sim
			eta_at_horn = t.eta()
		if chime_at_open > 0 and not t.doors_open and horns_at_close < 0: horns_at_close = t.horns
		var e: float = t.eta()
		if e > eta_prev + 0.001 and t.phase == "run" and t.dir < 0.0 and seen.is_empty(): monotonic = false
		eta_prev = e
		if seen.has("depart") and t.phase == "run": break
	print("TT phases ", str(seen))
	print("TT chime at open ", chime_at_open, " horns at close ", horns_at_close, " chimes ", t.chimes, " horns ", t.horns)
	print("TT dwell ", snappedf(t_horn - t_doors, 0.1), " s; eta at doors ", snappedf(eta_at_doors, 0.1), " at horn ", snappedf(eta_at_horn, 0.1), " eta start ", snappedf(eta_start, 0.1), " monotonic ", monotonic)
	var ok: bool = seen.has("arrive") and seen.has("doors") and seen.has("wait") and seen.has("depart") \
		and chime_at_open == 1 and horns_at_close == 3 and t.chimes == 1 and t.horns == 3 \
		and (t_horn - t_doors) > 88.0 and (t_horn - t_doors) < 95.0 and eta_at_doors > 90.0 and eta_at_horn < eta_at_doors and eta_start > 1.0
	print("TT ", "PASS" if ok else "FAIL")
	quit()
