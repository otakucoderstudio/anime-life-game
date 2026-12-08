extends SceneTree
# What is actually cut into house 4's shell walls, read from the mesh rather than from a document or a collider list.
#
# The physics scan I tried first was the wrong instrument: it reported "open" whenever the first hit was outside the
# wall's thickness band, which is not the same thing as a hole, and a ray aimed the wrong way reports a wall as
# missing. This walks the shell's own triangles instead: take every triangle that lies in a wall's thickness band,
# project it onto that wall's plane, rasterise it on a 1 cm grid, and the holes are what is left over. No physics,
# no direction to get wrong, and the answer is the geometry the player sees.
#
#   timeout 110 xvfb-run -a -s "-screen 0 1280x720x24" Godot_v4.3-stable_linux.x86_64 --path anime-life \
#     --rendering-driver opengl3 --resolution 1280x720 -s tests/h4walls.gd
const ROOM := "et_house_4_int"
var m: Node
var shell: Node3D
var org := Vector3.ZERO
var tris: Array = []      # world-space triangles of the shell, as [a, b, c]

func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter(ROOM, Vector3(0, 0, -40))
	for i in 90: await process_frame
	shell = m.interior.outer_shell
	if shell == null: print("H4 no shell"); quit(1); return
	org = m.interior.global_position
	for mi in shell.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		var gt := m3.global_transform
		for s in m3.mesh.get_surface_count():
			var arr := m3.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var order: PackedInt32Array = PackedInt32Array()
			if idx != null: order = idx
			else:
				order.resize(v.size()); for i in v.size(): order[i] = i
			for t in range(0, order.size() - 2, 3):
				tris.append([gt * v[order[t]] - org, gt * v[order[t + 1]] - org, gt * v[order[t + 2]] - org])
	print("H4 shell triangles %d" % tris.size())
	# the wall planes, from the parent's numbers, in the room's frame
	_front()
	_side("east", 2.9167, 3.0613)
	_side("west", -3.0613, -2.9167)
	quit()

# The front wall: z band, projected onto (x, y). Prints the hole in the door region and whether the wall is filled
# above the head.
func _front() -> void:
	var zlo := -2.4200
	var zhi := -2.2550
	var cover := {}
	var zmin := 9.0
	var zmax := -9.0
	for t in tris:
		var a: Vector3 = t[0]; var b: Vector3 = t[1]; var c: Vector3 = t[2]
		if minf(a.z, minf(b.z, c.z)) < zlo or maxf(a.z, maxf(b.z, c.z)) > zhi: continue
		zmin = minf(zmin, minf(a.z, minf(b.z, c.z))); zmax = maxf(zmax, maxf(a.z, maxf(b.z, c.z)))
		_raster(cover, Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(c.x, c.y))
	print("H4 front wall: %d cells covered, z %.4f..%.4f" % [cover.size(), zmin, zmax])
	# the door: the largest hole in the wall around x 0
	var hole: Vector4 = _hole(cover, -1.40, 1.40, 0.10, 3.40)
	print("H4 front door hole: x %.4f..%.4f (%.4f wide), y %.4f..%.4f (%.4f high)" % [hole.x, hole.z, hole.z - hole.x, hole.y, hole.w, hole.w - hole.y])
	# is there wall above the hole, and where does it start
	var fill_y := -1.0
	var yy := hole.w + 0.02
	while yy < 3.40:
		if cover.has(_key(0.0, yy)): fill_y = yy; break
		yy += 0.02
	if fill_y < 0.0:
		print("H4 front above the head: NOTHING at x 0.0 up to y 3.40 - the slot is open to the top of the wall")
	else:
		print("H4 front above the head: wall starts at y %.4f at x 0.0, gap above the %.4f head is %.4f" % [fill_y, hole.w, fill_y - hole.w])
	# the five window rectangles, are they covered by wall today
	var wins := {"front": [Vector4(-2.7479, -1.4945, 1.3000, 2.5000)]}
	for k in wins:
		for r in wins[k]:
			var n := 0
			for gx in 9:
				for gy in 9:
					var x: float = lerp(r.x, r.y, float(gx) / 8.0)
					var y: float = lerp(r.z, r.w, float(gy) / 8.0)
					if cover.has(_key(x, y)): n += 1
			print("H4 window %s x %.4f..%.4f y %.4f..%.4f: %d of 81 samples are wall" % [k, r.x, r.y, r.z, r.w, n])

func _side(nm: String, xlo: float, xhi: float) -> void:
	var cover := {}
	var xmin := 9.0
	var xmax := -9.0
	for t in tris:
		var a: Vector3 = t[0]; var b: Vector3 = t[1]; var c: Vector3 = t[2]
		if minf(a.x, minf(b.x, c.x)) < xlo - 0.001 or maxf(a.x, maxf(b.x, c.x)) > xhi + 0.001: continue
		xmin = minf(xmin, minf(a.x, minf(b.x, c.x))); xmax = maxf(xmax, maxf(a.x, maxf(b.x, c.x)))
		_raster(cover, Vector2(a.z, a.y), Vector2(b.z, b.y), Vector2(c.z, c.y))
	print("H4 %s wall: %d cells covered, x %.4f..%.4f" % [nm, cover.size(), xmin, xmax])
	for zr in [[1.1114, 2.2864], [-1.2387, -0.0636]]:
		var n := 0
		for gz in 9:
			for gy in 9:
				var z: float = lerp(float(zr[0]), float(zr[1]), float(gz) / 8.0)
				var y: float = lerp(1.30, 2.50, float(gy) / 8.0)
				if cover.has(_key(z, y)): n += 1
		print("H4 window %s z %.4f..%.4f y 1.3000..2.5000: %d of 81 samples are wall" % [nm, float(zr[0]), float(zr[1]), n])

func _key(u: float, v: float) -> String:
	return "%d,%d" % [int(round(u / 0.02)), int(round(v / 0.02))]

# A triangle rasterised into 1 cm cells in (u, v). Coarse bounding-box fill with a barycentric test: slow enough to
# be honest, fast enough for a few thousand triangles.
func _raster(cover: Dictionary, a: Vector2, b: Vector2, c: Vector2) -> void:
	var lo := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)))
	var hi := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)))
	var d := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
	if absf(d) < 1e-12: return
	var u := lo.x
	while u <= hi.x:
		var v := lo.y
		while v <= hi.y:
			var l1 := ((b.y - c.y) * (u - c.x) + (c.x - b.x) * (v - c.y)) / d
			var l2 := ((c.y - a.y) * (u - c.x) + (a.x - c.x) * (v - c.y)) / d
			var l3 := 1.0 - l1 - l2
			if l1 >= -0.001 and l2 >= -0.001 and l3 >= -0.001: cover[_key(u, v)] = true
			v += 0.02
		u += 0.02

# The biggest hole touching the middle of the wall: walk out from (0, 1.0) while cells are empty.
func _hole(cover: Dictionary, ulo: float, uhi: float, vlo: float, vhi: float) -> Vector4:
	var x0 := 0.0
	var x1 := 0.0
	var y0 := 1.0
	var y1 := 1.0
	while x0 > ulo and not cover.has(_key(x0 - 0.02, 1.0)): x0 -= 0.02
	while x1 < uhi and not cover.has(_key(x1 + 0.02, 1.0)): x1 += 0.02
	while y0 > vlo and not cover.has(_key(0.0, y0 - 0.02)): y0 -= 0.02
	while y1 < vhi and not cover.has(_key(0.0, y1 + 0.02)): y1 += 0.02
	return Vector4(x0, y0, x1, y1)
