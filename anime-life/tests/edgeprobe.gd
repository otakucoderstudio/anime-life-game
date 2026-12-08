extends SceneTree
# WHERE THE WALL REALLY ENDS. The doorway finder reports the opening's edges as the two nearest vertex columns on the front
# plane, and on the tall shells that leaves a strip of the opening uncovered. This prints the columns on every plane inside
# the wall's thickness, so the opening's real edges can be read off the mesh instead of guessed at.
var m
func _initialize():
	var kinds := Array(OS.get_environment("PROBE_KINDS").split(","))
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	for kind in kinds:
		await m._enter_fade(kind, Vector3(9.72, 0, -15.02))
		for i in 18: await process_frame
		var ins = m.interior
		if ins == null: continue
		var pts: Array[Vector3] = []
		ins._collect_verts(ins, pts)
		var fz: float = ins._front_z
		var iz: float = ins._wall_inner_z
		print("PROBE ", kind, " front_z=", fz, " inner_z=", iz, " door_x=", ins.door_x, " verts=", pts.size())
		var z := fz - 0.01
		while z < iz + 0.13:
			var cols: Array[float] = []
			for p in pts:
				if absf(p.z - z) < 0.006 and p.y > 0.2 and p.y < 2.2: cols.append(p.x)
			cols.sort()
			var merged: Array[float] = []
			for x in cols:
				if merged.is_empty() or absf(x - merged[merged.size() - 1]) > 0.02: merged.append(x)
			if merged.size() > 1:
				var s := ""
				for c in merged: s += "%.3f " % c
				print("  z=%.3f n=%d cols: %s" % [z, merged.size(), s])
			z += 0.01
		print("  HOLES ", ins._holes)
	quit()
