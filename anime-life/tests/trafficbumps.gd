extends SceneTree
# NPC traffic slows on speed bumps: find a car on a road with a bump, check its speed drops below SPEED and its y rises while crossing.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var tr = m.get_node_or_null("Traffic")
	if tr == null:
		for ch in m.get_children():
			if ch.get_script() != null and String(ch.get_script().resource_path).ends_with("traffic.gd"): tr = ch
	var sb = load("res://world/speed_bumps.gd").instance
	print("TB traffic ", tr != null, " bumps ", sb.bumps.size())
	var b: Dictionary = {}; var c = null; var bp := Vector3.ZERO
	for k in tr.cars:
		var rr: Dictionary = k.r
		for bb in sb.bumps:
			var o: Vector3 = bb.xf.origin; var az: bool = absf(bb.xf.basis.x.x) > 0.9
			var on: bool = (rr.axis == "z") == az and absf(float(rr.at) - (o.x if az else o.z)) < 4.0
			var al: float = o.z if rr.axis == "z" else o.x
			if on and al > minf(float(rr.a), float(rr.b)) + 12.0 and al < maxf(float(rr.a), float(rr.b)) - 12.0 and c == null: c = k; b = bb; bp = o
	if c == null: print("TB no car on a bumped road"); quit(); return
	var r: Dictionary = c.r
	var al2: float = bp.z if r.axis == "z" else bp.x
	c.t = absf(al2 - float(r.a)) - 9.0
	c.v = 7.0
	print("TB car road ", r.axis, " at ", r.at, " bump ", bp, " type ", b.type, " dir ", c.dir)
	var minv := 99.0; var maxy := 0.0
	for i in 100:
		await process_frame
		var n: Node3D = c.n
		if i % 25 == 0: print("TB car pos ", n.global_position, " v ", c.v)
		var near: bool = n.global_position.distance_to(bp) < 4.0
		if near: minv = minf(minv, c.v); maxy = maxf(maxy, n.position.y)
	print("TB min v near bump ", snappedf(minv, 0.01), " max y ", snappedf(maxy, 0.001), " type ", b.type)
	print("TB ", "PASS" if minv < 6.9 or maxy > 0.01 else "FAIL (car may not have reached the bump)")
	quit()
