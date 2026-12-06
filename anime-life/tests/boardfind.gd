extends SceneTree
# Where is the cafe's menu board? The board is the one dark green surface in the room, so find it by colour: vertical
# triangles whose baked colour is dark and green-dominant, then report their bounding box. If that comes back as a clean
# rectangle about 1.7 x 1.1 m on a wall, that is the board and its own quad can be placed on it.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/boardfind.gd
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	var room: Node3D = m.interior
	var shell: MeshInstance3D = null
	for n in room.find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name).contains("interior_"): shell = n
	var arr := shell.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var box := AABB()
	var have := false
	var n_green := 0
	var zs := {}
	var xs := {}
	var i := 0
	while i + 2 < idx.size():
		var c0: Color = cols[idx[i]]
		var lum: float = 0.2126 * c0.r + 0.7152 * c0.g + 0.0722 * c0.b
		# dark, and green is the dominant channel: that is the board and nothing else in this room is that colour
		# loose on purpose: the board is a teal-green whose blue sits close to its green, and a strict "green dominant" test
		# missed it. Dark, with green above red, is enough to separate it from the cream walls and the brown furniture.
		if lum < 0.34 and c0.g > c0.r * 1.25 and c0.g > c0.b * 1.02:
			var a := verts[idx[i]]; var b := verts[idx[i + 1]]; var c := verts[idx[i + 2]]
			var nrm := (b - a).cross(c - a).normalized()
			if absf(nrm.y) < 0.4:
				for v in [a, b, c]:
					if not have: box = AABB(v, Vector3.ZERO); have = true
					else: box = box.expand(v)
				n_green += 1
				# print each triangle, because 16 of them is small enough to read: the board is the flat group on one wall
				print("tri x ", "%.2f" % minf(a.x, minf(b.x, c.x)), "..", "%.2f" % maxf(a.x, maxf(b.x, c.x)),
					"  y ", "%.2f" % minf(a.y, minf(b.y, c.y)), "..", "%.2f" % maxf(a.y, maxf(b.y, c.y)),
					"  z ", "%.2f" % minf(a.z, minf(b.z, c.z)), "..", "%.2f" % maxf(a.z, maxf(b.z, c.z)),
					"  col #", c0.to_html(false))
				var kz := "%.2f" % snappedf(absf((a.z + b.z + c.z) / 3.0), 0.05)
				zs[kz] = int(zs.get(kz, 0)) + 1
				var kx := "%.2f" % snappedf(absf((a.x + b.x + c.x) / 3.0), 0.05)
				xs[kx] = int(xs.get(kx, 0)) + 1
		i += 3
	print("green vertical tris=", n_green)
	if n_green > 0:
		print("box x ", "%.2f" % box.position.x, "..", "%.2f" % box.end.x, "  y ", "%.2f" % box.position.y, "..", "%.2f" % box.end.y,
			"  z ", "%.2f" % box.position.z, "..", "%.2f" % box.end.z)
	var kz2 := zs.keys(); kz2.sort()
	print("by |z|: ", kz2.map(func(k): return [k, zs[k]]))
	var kx2 := xs.keys(); kx2.sort()
	print("by |x|: ", kx2.map(func(k): return [k, xs[k]]))
	quit()
