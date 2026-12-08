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
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var mat: StandardMaterial3D = am.surface_get_material(0)
	print("CAP3 material %s | albedo_texture %s | uv_scale %s | vcol_srgb %s | albedo %s" % [mat.resource_name, str(mat.albedo_texture.resource_path if mat.albedo_texture != null else "none"), str(mat.uv1_scale), str(mat.vertex_color_is_srgb), str(mat.albedo_color)])
	var a0 := 0; var a1 := 0; var other := 0
	for c in cols:
		if abs(c.a) < 0.01: a0 += 1
		elif abs(c.a - 1.0) < 0.01: a1 += 1
		else: other += 1
	print("CAP3 vertex colours over the whole mesh: %d with alpha 0, %d with alpha 1, %d other" % [a0, a1, other])
	var capu := []
	var capa := []
	var caprgb := []
	for f in idx.size() / 3:
		var i0 := idx[f * 3]; var i1 := idx[f * 3 + 1]; var i2 := idx[f * 3 + 2]
		if abs(verts[i0].y - 4.3800) < 0.0005 and abs(verts[i1].y - 4.3800) < 0.0005 and abs(verts[i2].y - 4.3800) < 0.0005:
			for i in [i0, i1, i2]:
				if uvs.size() == verts.size(): capu.append(uvs[i])
				capa.append(cols[i].a); caprgb.append(cols[i])
			break
	print("CAP3 first cap triangle UVs %s" % str(capu))
	print("CAP3 first cap triangle vertex colours %s" % str(caprgb))
	print("CAP3 done")
	quit()
