extends SceneTree
# WHERE THE SOFA AND THE TABLE ACTUALLY ARE, from the loaded interior: world-space AABB per colour cluster, plus the
# file hash and vertex count of the interior that is really loaded. Colour is the only separator in her mesh - one
# material, vertex colours, no textures - so the clusters are the furniture.
const GLB := "res://assets/models/easttown/interiors/et_house_1_int.glb"

func _initialize():
	var f := FileAccess.open(GLB, FileAccess.READ)
	var bytes := f.get_buffer(f.get_length())
	print("FILE %s bytes=%d sha256=%s" % [GLB, bytes.size(), FileAccess.get_sha256(GLB)])
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	var err := doc.append_from_buffer(bytes, "", st)
	if err != OK: print("LOAD failed %d" % err); quit(); return
	var scene := doc.generate_scene(st)
	root.add_child(scene)
	var clusters := {}
	var verts := 0
	var tris := 0
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var arr = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var col = arr[Mesh.ARRAY_COLOR]
			verts += v.size()
			tris += (idx.size() / 3) if idx != null else (v.size() / 3)
			for i in v.size():
				var p: Vector3 = m.global_transform * v[i]
				var c := Color(1, 1, 1)
				if col != null and i < col.size(): c = col[i]
				var key := "%d%d%d" % [int(c.r * 3.0), int(c.g * 3.0), int(c.b * 3.0)]
				var a = clusters.get(key)
				if a == null:
					clusters[key] = {"n": 1, "min": p, "max": p, "c": c}
				else:
					a["n"] = int(a["n"]) + 1
					a["min"] = Vector3(minf(a["min"].x, p.x), minf(a["min"].y, p.y), minf(a["min"].z, p.z))
					a["max"] = Vector3(maxf(a["max"].x, p.x), maxf(a["max"].y, p.y), maxf(a["max"].z, p.z))
	print("MESH verts=%d tris=%d clusters=%d" % [verts, tris, clusters.size()])
	var rows := []
	for k in clusters:
		var a = clusters[k]
		var sz: Vector3 = a["max"] - a["min"]
		if int(a["n"]) < 60: continue
		rows.append([int(a["n"]), k, a["min"], a["max"], sz, a["c"]])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	for r in rows:
		print("CLUSTER key=%s n=%d x[%.2f..%.2f] y[%.2f..%.2f] z[%.2f..%.2f] size=(%.2f,%.2f,%.2f) rgb=(%.2f,%.2f,%.2f)" % [
			r[1], r[0], r[2].x, r[3].x, r[2].y, r[3].y, r[2].z, r[3].z, r[4].x, r[4].y, r[4].z, r[5].r, r[5].g, r[5].b])
	# WHAT IS IN THE BAND. Her claim is that nothing but a side table sits between z 0.38 and 2.63; this says what the
	# loaded mesh actually has there, at furniture height, and the same for the strip she says the sofa is in.
	for reg in [["band_z0.38_2.63", 0.38, 2.63], ["strip_z-1.63_0.33", -1.63, 0.33]]:
		var lo: float = reg[1]; var hi: float = reg[2]
		var n := 0; var mn := Vector3(999, 999, 999); var mx := Vector3(-999, -999, -999)
		var bins := {}
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for s2 in m.mesh.get_surface_count():
				var arr = m.mesh.surface_get_arrays(s2)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var col = arr[Mesh.ARRAY_COLOR]
				for i in v.size():
					var p2: Vector3 = m.global_transform * v[i]
					if p2.z < lo or p2.z > hi: continue
					if p2.y < 0.28 or p2.y > 1.30: continue
					n += 1
					mn = Vector3(minf(mn.x, p2.x), minf(mn.y, p2.y), minf(mn.z, p2.z))
					mx = Vector3(maxf(mx.x, p2.x), maxf(mx.y, p2.y), maxf(mx.z, p2.z))
					var c2 := Color(1, 1, 1)
					if col != null and i < col.size(): c2 = col[i]
					var k2 := "%d%d%d" % [int(c2.r * 3.0), int(c2.g * 3.0), int(c2.b * 3.0)]
					bins[k2] = int(bins.get(k2, 0)) + 1
		print("REGION %s n=%d x[%.2f..%.2f] y[%.2f..%.2f] z[%.2f..%.2f] bins=%s" % [reg[0], n, mn.x, mx.x, mn.y, mx.y, mn.z, mx.z, str(bins)])
	quit()
