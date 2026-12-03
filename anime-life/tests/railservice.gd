extends SceneTree
# both B2 sets must shuttle their leg, follow the rail height, hold at their platform, and the south set must drop the Av5 gates
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var ok := true
	for pair in [[m.train, 12.0, 150.5, 100.0, -0.05, true], [m.train_north, -104.0, -47.0, -67.0, -5.55, false]]:
		var t = pair[0]
		var lo := 999.0; var hi := -999.0; var held := 0; var y_at := 999.0; var down := 0; var up := 0
		var st := {}
		for i in 3000:
			t.step(0.1)
			st = t.state()
			lo = minf(lo, st.z); hi = maxf(hi, st.z)
			if String(t.phase) != "run": held += 1
			if absf(st.z - float(pair[3])) < 1.0: y_at = st.y
			if st.gates:
				down += 1
			else:
				up += 1
		print("TS ", t.name, " z ", lo, "..", hi, " y ", y_at, " held ", held, " gates down ", down)
		ok = ok and lo <= float(pair[1]) + 0.01 and hi >= float(pair[2]) - 0.01 and absf(y_at - float(pair[4])) < 0.02 and held > 20
		if pair[5]: ok = ok and down > 0 and up > 0
	print("TS ", "PASS" if ok else "FAIL")
	quit()
