extends SceneTree
var m: Node
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	var seen := 0
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		seen += 1
		var am: ArrayMesh = mi.mesh if mi.mesh is ArrayMesh else null
		if am == null:
			print("VCOL %-28s mesh %s (not ArrayMesh) vis %s" % [str(mi.name), mi.mesh.get_class(), str(mi.is_visible_in_tree())])
			continue
		for s in am.get_surface_count():
			var arr := am.surface_get_arrays(s)
			var nv: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var has := arr[Mesh.ARRAY_COLOR] != null
			var amin := 9.0; var amax := -9.0; var sum := 0.0
			if has:
				var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
				for k in c:
					amin = min(amin, k.a); amax = max(amax, k.a); sum += k.a
			print("VCOL %-28s surf %d verts %5d COLOR_0 %s alpha %s" % [str(mi.name), s, nv, ("yes" if has else "NO"), ("min %.3f max %.3f mean %.3f" % [amin, amax, sum / max(1.0, float(nv))] if has else "n/a")])
	print("VCOL meshes seen %d" % seen)
	print("VCOL done")
	quit()
