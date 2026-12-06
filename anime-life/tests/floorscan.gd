extends SceneTree
# Where is the cafe floor actually? Counts horizontal triangles by facing and height band with their total area, so the
# floor class can be defined by measurement instead of by a guess at y < 0.2.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/floorscan.gd
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	var room: Node3D = m.interior
	for n in room.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not String(mi.name).contains("interior_cafe"): continue
		var arr := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var bands := {}
		var i := 0
		while i + 2 < idx.size():
			var a := verts[idx[i]]; var b := verts[idx[i + 1]]; var c := verts[idx[i + 2]]
			var nrm := (b - a).cross(c - a).normalized()
			var area := (b - a).cross(c - a).length() * 0.5
			var ctr := (a + b + c) / 3.0
			if absf(nrm.y) > 0.7:
				var key := "%s y=%.1f" % ["up" if nrm.y > 0.0 else "down", round(ctr.y * 10.0) / 10.0]
				if not bands.has(key): bands[key] = [0, 0.0]
				var e = bands[key]
				e[0] += 1
				e[1] += area
				bands[key] = e
			i += 3
		var list := []
		for k in bands: list.append([k, bands[k][0], bands[k][1]])
		list.sort_custom(func(x, y): return x[2] > y[2])
		for k in mini(10, list.size()):
			print("  ", list[k][0], " tris=", list[k][1], " area=", "%.1f" % list[k][2], " m2")
	quit()
