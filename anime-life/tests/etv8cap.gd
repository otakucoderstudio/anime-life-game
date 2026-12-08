extends SceneTree
var m: Node
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	var mi: MeshInstance3D = m.interior.find_children("*et_house_1_int*", "MeshInstance3D", true, false)[0]
	var am: ArrayMesh = mi.mesh
	var arr := am.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var up := 0; var down := 0; var other := 0
	var minx := 99.0; var maxx := -99.0; var minz := 99.0; var maxz := -99.0
	var listed := 0
	for f in idx.size() / 3:
		var a := verts[idx[f * 3]]; var b := verts[idx[f * 3 + 1]]; var c := verts[idx[f * 3 + 2]]
		if abs(a.y - 4.3800) < 0.0005 and abs(b.y - 4.3800) < 0.0005 and abs(c.y - 4.3800) < 0.0005:
			var n := (b - a).cross(c - a).normalized()
			if n.y > 0.9: up += 1
			elif n.y < -0.9: down += 1
			else: other += 1
			minx = min(minx, min(a.x, min(b.x, c.x))); maxx = max(maxx, max(a.x, max(b.x, c.x)))
			minz = min(minz, min(a.z, min(b.z, c.z))); maxz = max(maxz, max(a.z, max(b.z, c.z)))
			if listed < 6:
				print("CAP tri %d | (%.4f, %.4f, %.4f) (%.4f, %.4f, %.4f) (%.4f, %.4f, %.4f) | normal.y %.3f" % [f, a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, n.y])
				listed += 1
	print("CAP at y 4.3800: %d up, %d down, %d other | x %.4f..%.4f z %.4f..%.4f" % [up, down, other, minx, maxx, minz, maxz])
	print("CAP done")
	quit()
