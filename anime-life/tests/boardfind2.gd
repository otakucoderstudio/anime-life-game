extends SceneTree
# Find the menu board: a big vertical surface inside the wall band that is NOT plaster. Groups wall-band triangles by their
# baked colour and reports the largest groups with the box each one covers, so the board shows up as a large dark group.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/boardfind2.gd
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
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr.size() > Mesh.ARRAY_COLOR and arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	print("mesh has vertex colours=", cols.size() > 0, " count=", cols.size())
	var groups := {}
	var i := 0
	while i + 2 < idx.size():
		var a := verts[idx[i]]; var b := verts[idx[i + 1]]; var c := verts[idx[i + 2]]
		var nrm := (b - a).cross(c - a).normalized()
		var ctr := (a + b + c) / 3.0
		var near: bool = absf(room.hx - absf(ctr.x)) < 0.50 or absf(room.hz - absf(ctr.z)) < 0.50
		if absf(nrm.y) < 0.3 and near and ctr.y > 1.15 and ctr.y < 2.95 and cols.size() > 0:
			var col: Color = cols[idx[i]]
			var key := "%d_%d_%d" % [int(col.r * 16.0), int(col.g * 16.0), int(col.b * 16.0)]
			if not groups.has(key):
				groups[key] = {"n": 0, "c": col, "box": AABB(a, Vector3.ZERO).expand(b).expand(c)}
			var g: Dictionary = groups[key]
			g["n"] = int(g["n"]) + 1
			g["box"] = (g["box"] as AABB).expand(a).expand(b).expand(c)
			groups[key] = g
		i += 3
	var keys := groups.keys()
	keys.sort_custom(func(x, y): return int(groups[x]["n"]) > int(groups[y]["n"]))
	print("largest wall-band colour groups:")
	for k in keys.slice(0, 8):
		var g2: Dictionary = groups[k]
		var bx: AABB = g2["box"]
		var col2: Color = g2["c"]
		print("  n=", g2["n"], " colour #", col2.to_html(false),
			"  x ", "%.2f" % bx.position.x, "..", "%.2f" % bx.end.x,
			"  y ", "%.2f" % bx.position.y, "..", "%.2f" % bx.end.y,
			"  z ", "%.2f" % bx.position.z, "..", "%.2f" % bx.end.z)
	quit()
