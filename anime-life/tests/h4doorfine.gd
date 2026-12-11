extends SceneTree
# The door edges to 1 mm, on the built room's shell, by rasterising the wall band's own triangles. The 2 cm raster
# could not separate a 2.18 head from a 2.20 one; this can.
const BAND := Vector2(-2.4200, -2.2500)

var tris: Array = []
var by_depth := {}

func _initialize() -> void:
	var inst: Node3D = (load("res://assets/models/easttown/et_house_4_green_bungalow.glb") as PackedScene).instantiate()
	root.add_child(inst)
	for i in 4: await process_frame
	var meshes: Array = []
	if inst is MeshInstance3D: meshes.append(inst)
	meshes.append_array(inst.find_children("*", "MeshInstance3D", true, false))
	for mi in meshes:
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		for s in m3.mesh.get_surface_count():
			var a := m3.mesh.surface_get_arrays(s)
			var v := a[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var idx = a[Mesh.ARRAY_INDEX]
			var order: PackedInt32Array = PackedInt32Array()
			if idx != null: order = idx
			else:
				order.resize(v.size()); for i in v.size(): order[i] = i
			for t in range(0, order.size() - 2, 3):
				var p := [v[order[t]], v[order[t+1]], v[order[t+2]]]
				var ok := true
				for q in p:
					if q.z < BAND.x - 0.001 or q.z > BAND.y + 0.001: ok = false
				if ok:
					var t2 := [Vector2(p[0].x, p[0].y), Vector2(p[1].x, p[1].y), Vector2(p[2].x, p[2].y)]
					tris.append(t2)
					var dk := "%.4f" % p[0].z
					if not by_depth.has(dk): by_depth[dk] = []
					(by_depth[dk] as Array).append(t2)
	print("FINE front wall band: %d triangles" % tris.size())
	# The walk reports a jamb about one cell narrow, because a cell straddling the edge counts as wall. Rather than
	# argue about the size of that bias, measure it: a synthetic jamb of known width and lean, through the same walk.
	var jamb: Array = []
	# a wall with a trapezoid opening, 1.0200 wide at y 0.2000 narrowing by 0.0186 per metre, as her triangles 16/17/24/25
	var y0 := 0.2000; var y1 := 3.2000
	var xa0 := 0.5100; var xa1 := 0.4821
	jamb.append([Vector2(1.4000, y0), Vector2(xa0, y0), Vector2(xa1, y1)])
	jamb.append([Vector2(1.4000, y0), Vector2(xa1, y1), Vector2(1.4000, y1)])
	jamb.append([Vector2(-1.4000, y0), Vector2(-xa0, y0), Vector2(-xa1, y1)])
	jamb.append([Vector2(-1.4000, y0), Vector2(-xa1, y1), Vector2(-1.4000, y1)])
	for probe in [[0.5000, 0.4000], [2.0000, 1.0000], [2.1000, 1.1000], [3.0000, 1.9000]]:
		var yy: float = probe[0]
		var truth: float = 2.0 * (xa0 + (xa1 - xa0) * (yy - y0) / (y1 - y0))
		print("FINE bias at y %.2f: walk says %.4f, the triangles say %.4f, bias %.4f (%.2f mm per jamb)" % [
			yy, _width(jamb, yy), truth, truth - _width(jamb, yy), (truth - _width(jamb, yy)) * 500.0])
	# the door's bottom edge, walked down from the middle of the opening
	var yb := 1.0000
	var low_open := 1.0
	while yb > 0.0:
		if _cov(0.0, yb):
			break
		low_open = yb
		yb = snappedf(yb - 0.001, 0.0001)
	print("FINE door bottom: last open y %.3f, first solid below it %.3f" % [low_open, yb])
	# per plane, because a width measured across the whole thickness is the narrowest face in it, not any one face
	var dks := by_depth.keys(); dks.sort()
	for dk in dks:
		var grp: Array = by_depth[dk]
		var w27 := _width(grp, 0.2700)
		var w21 := _width(grp, 2.1900)
		var hd := _head(grp)
		print("FINE plane z %s: %d tris, width at y 0.27 %.4f, at y 2.19 %.4f, head %.3f" % [dk, grp.size(), w27, w21, hd])
	# head: walk up in 1 mm steps at three x positions and report the last open and first solid y
	for xx in [0.0, -0.30, 0.30]:
		var last_open := 0.0
		var first_solid := -1.0
		var y := 1.8000
		while y <= 2.3000:
			if _cov(xx, y):
				if first_solid < 0.0: first_solid = y
			else:
				if first_solid < 0.0: last_open = y
			y = snappedf(y + 0.001, 0.0001)
		print("FINE head at x %.2f: last open y %.3f, first solid y %.3f" % [xx, last_open, first_solid])
	# width: walk out from the centre in 1 mm steps at two heights
	for yy in [0.2700, 0.4000, 1.0000, 2.1000, 2.1900]:
		var lo := 0.0
		var x := 0.0
		while x > -1.2000 and not _cov(x, yy):
			lo = x; x = snappedf(x - 0.001, 0.0001)
		var hi := 0.0
		x = 0.0
		while x < 1.2000 and not _cov(x, yy):
			hi = x; x = snappedf(x + 0.001, 0.0001)
		print("FINE width at y %.2f: open x %.3f..%.3f, %.4f wide" % [yy, lo, hi, hi - lo])
	quit()

func _width(grp: Array, yy: float) -> float:
	var lo := 0.0
	var x := 0.0
	while x > -1.2000 and not _cov_in(grp, x, yy):
		lo = x; x = snappedf(x - 0.001, 0.0001)
	var hi := 0.0
	x = 0.0
	while x < 1.2000 and not _cov_in(grp, x, yy):
		hi = x; x = snappedf(x + 0.001, 0.0001)
	return hi - lo

func _head(grp: Array) -> float:
	var y := 1.8000
	var last_open := 0.0
	while y <= 2.3000:
		if _cov_in(grp, 0.0, y): return y
		last_open = y
		y = snappedf(y + 0.001, 0.0001)
	return -1.0

func _cov_in(grp: Array, x: float, y: float) -> bool:
	var p := Vector2(x, y)
	for t in grp:
		var a: Vector2 = t[0]; var b: Vector2 = t[1]; var c: Vector2 = t[2]
		var d: float = (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
		if absf(d) < 1e-12: continue
		var l1: float = ((b.y - c.y) * (p.x - c.x) + (c.x - b.x) * (p.y - c.y)) / d
		var l2: float = ((c.y - a.y) * (p.x - c.x) + (a.x - c.x) * (p.y - c.y)) / d
		if l1 >= -0.0005 and l2 >= -0.0005 and 1.0 - l1 - l2 >= -0.0005: return true
	return false

func _cov(x: float, y: float) -> bool:
	var p := Vector2(x, y)
	for t in tris:
		var a: Vector2 = t[0]; var b: Vector2 = t[1]; var c: Vector2 = t[2]
		var d: float = (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
		if absf(d) < 1e-12: continue
		var l1: float = ((b.y - c.y) * (p.x - c.x) + (c.x - b.x) * (p.y - c.y)) / d
		var l2: float = ((c.y - a.y) * (p.x - c.x) + (a.x - c.x) * (p.y - c.y)) / d
		var l3: float = 1.0 - l1 - l2
		if l1 >= -0.0005 and l2 >= -0.0005 and l3 >= -0.0005: return true
	return false
