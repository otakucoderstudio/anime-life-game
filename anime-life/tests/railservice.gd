extends SceneTree
# the B2 set must shuttle the south leg, follow the rail height, hold at the S2 platform, and put the Av5 gates down
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var t = m.train
	var lo := 999.0; var hi := -999.0; var closed_at := []; var y_xing := 999.0; var held := 0
	var st := {}
	for i in 3000:
		t.step(0.1)
		st = t.state()
		lo = minf(lo, st.z); hi = maxf(hi, st.z)
		if st.gates and closed_at.size() < 200: closed_at.append(snappedf(st.z, 0.5))
		if absf(st.z - 100.0) < 1.0: y_xing = st.y
		if st.dwell > 0.0: held += 1
	print("TS z range ", lo, " .. ", hi, " y at crossing ", y_xing)
	print("TS held frames ", held, " gates down while leading end in ", str(closed_at.slice(0, 6)), " .. ", str(closed_at.slice(-3)))
	print("TS gates open at the end ", not st.gates)
	var ok: bool = lo <= 12.01 and hi >= 150.49 and absf(y_xing - (-0.05)) < 0.02 and held > 20 and closed_at.size() > 0 and not st.gates
	print("TS ", "PASS" if ok else "FAIL")
	quit()
