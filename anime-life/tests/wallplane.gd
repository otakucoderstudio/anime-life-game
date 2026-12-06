extends SceneTree
# Where is the cafe's inner wall plane, really? The repaint's plane test needs the mesh's own number, not the spec's hx.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	var room = m.interior
	var shell: MeshInstance3D = null
	for n in room.find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name).contains("interior_"): shell = n
	var arr := shell.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var mx := 0.0; var mz := 0.0
	var hist := {}
	var i := 0
	while i + 2 < idx.size():
		var a := verts[idx[i]]; var b := verts[idx[i + 1]]; var c := verts[idx[i + 2]]
		var nrm := (b - a).cross(c - a).normalized()
		if absf(nrm.y) < 0.35:
			var ctr := (a + b + c) / 3.0
			mx = maxf(mx, absf(ctr.x)); mz = maxf(mz, absf(ctr.z))
			if absf(nrm.x) > absf(nrm.z):
				var k := "x%.2f" % snappedf(absf(ctr.x), 0.05)
				hist[k] = int(hist.get(k, 0)) + 1
			else:
				var k2 := "z%.2f" % snappedf(absf(ctr.z), 0.05)
				hist[k2] = int(hist.get(k2, 0)) + 1
		i += 3
	print("spec hx=", room.hx, " hz=", room.hz, " mesh max |x|=", mx, " max |z|=", mz)
	var keys := hist.keys(); keys.sort()
	print("vertical faces: ", keys.map(func(k): return [k, hist[k]]))
	print("node name=", shell.name, " surfaces=", shell.mesh.get_surface_count())
	quit()
