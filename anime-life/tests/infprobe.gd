extends SceneTree
# Where is the front wall of each informal kit, and what does the finder do with it?
# Prints, per kit: the model's own bounds, the eight most populated z planes with their x spans and gaps,
# and what _find_wall_holes actually returned.
const KINDS := ["inf3_a_ochre_two", "inf3_b_blue_kiosk", "inf3_c_pink_tin_two", "inf3_d_mint_tin_low",
	"inf3_e_cream_three", "inf3_f_grey_unfinished", "inf3_g_yellow_tin_shop", "inf3_h_teal_three",
	"inf3_i_brick_row_three"]

func _initialize():
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/informal_v3.json"))
	var specs: Dictionary = d["specs"]
	for kind in KINDS:
		var spec: Dictionary = specs[kind]
		var ins = load("res://world/interior.gd").new()
		root.add_child(ins)
		ins.build(kind, spec, {})
		var inst = ins.shell
		var pts: Array[Vector3] = []
		ins._collect_verts(inst, pts)
		var zmin := INF; var zmax := -INF; var xmin := INF; var xmax := -INF; var ymin := INF; var ymax := -INF
		for p in pts:
			zmin = minf(zmin, p.z); zmax = maxf(zmax, p.z)
			xmin = minf(xmin, p.x); xmax = maxf(xmax, p.x)
			ymin = minf(ymin, p.y); ymax = maxf(ymax, p.y)
		print("\n=== %s  verts=%d  door_x=%.2f hx=%.2f hz=%.2f glb_cz=%s" % [kind, pts.size(), float(spec.door_x), float(spec.hx), float(spec.hz), str(spec.get("glb_cz", 0.0))])
		print("  bounds x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f" % [xmin, xmax, ymin, ymax, zmin, zmax])
		print("  finder: front_z=%.2f front_span=(%.2f,%.2f) holes=%s" % [ins._front_z, ins._front_span.x, ins._front_span.y, str(ins._holes)])
		# z plane histogram
		var hist := {}
		for p in pts:
			var k := int(round(p.z * 20.0))
			hist[k] = int(hist.get(k, 0)) + 1
		var keys := hist.keys()
		keys.sort_custom(func(a, b): return int(hist[a]) > int(hist[b]))
		for i in mini(8, keys.size()):
			var k2: int = keys[i]
			var wz := float(k2) / 20.0
			var xs: Array[float] = []
			for p in pts:
				if absf(p.z - wz) < 0.03: xs.append(p.x)
			xs.sort()
			var cols: Array[float] = []
			for x in xs:
				if cols.is_empty() or absf(x - cols[cols.size() - 1]) > 0.02: cols.append(x)
			var gaps := ""
			for j in range(cols.size() - 1):
				var g := cols[j + 1] - cols[j]
				if g > 0.35: gaps += " [%.2f..%.2f w%.2f]" % [cols[j], cols[j + 1], g]
			print("   z=%+.2f n=%d x %.2f..%.2f cols=%d gaps:%s" % [wz, int(hist[k2]), xs[0], xs[xs.size() - 1], cols.size(), gaps])
		# what the scanner makes of the two candidate planes, and the ys at the door gap's jamb
		for wz in [ins._front_z, ins._front_z + 0.05, 2.0]:
			print("   scan z=%.2f -> %s" % [wz, str(ins._scan_wall_plane(pts, wz))])
		var dxz: float = ins._front_z
		var ys: Array[float] = []
		for p in pts:
			if absf(p.z - dxz) < 0.07 and absf(p.x - (float(spec.door_x) - 0.25)) < 0.15: ys.append(p.y)
		ys.sort()
		print("   ys at door jamb x~%.2f: %s" % [float(spec.door_x) - 0.25, str(ys)])
		ins.queue_free()
	quit()
