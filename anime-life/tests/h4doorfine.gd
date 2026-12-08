extends SceneTree
# The door edges to 1 mm, on the built room's shell, by rasterising the wall band's own triangles. The 2 cm raster
# could not separate a 2.18 head from a 2.20 one; this can.
const BAND := Vector2(-2.4200, -2.2500)

var tris: Array = []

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
				if ok: tris.append([Vector2(p[0].x, p[0].y), Vector2(p[1].x, p[1].y), Vector2(p[2].x, p[2].y)])
	print("FINE front wall band: %d triangles" % tris.size())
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
