extends SceneTree
# PER OBJECT, FROM THE LOADED MESH. Her interior is one primitive, so the objects are the mesh's connected pieces:
# triangles that share a vertex position belong to the same piece. For each piece: vertex count and its own AABB, and
# whether any of her collider boxes has a top within 3 cm of that piece's own top surface.
const GLB := "res://assets/models/easttown/interiors/et_house_1_int.glb"
const SPEC := "res://data/east_town_v293/et_house_1_int.json"

var parent := []

func _find(a: int) -> int:
	while parent[a] != a:
		parent[a] = parent[parent[a]]
		a = parent[a]
	return a

func _union(a: int, b: int) -> void:
	var ra := _find(a); var rb := _find(b)
	if ra != rb: parent[rb] = ra

func _initialize():
	var f := FileAccess.open(GLB, FileAccess.READ)
	var bytes := f.get_buffer(f.get_length())
	print("FILE %s sha256=%s" % [GLB, FileAccess.get_sha256(GLB)])
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_buffer(bytes, "", st) != OK: print("LOAD FAILED"); quit(); return
	var scene := doc.generate_scene(st)
	root.add_child(scene)
	var verts := PackedVector3Array()
	var tris: Array = []
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var arr = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var base := verts.size()
			for i in v.size(): verts.append(m.global_transform * v[i])
			if idx != null:
				for i in range(0, idx.size(), 3): tris.append([base + idx[i], base + idx[i + 1], base + idx[i + 2]])
			else:
				for i in range(0, v.size(), 3): tris.append([base + i, base + i + 1, base + i + 2])
	print("MESH verts=%d tris=%d" % [verts.size(), tris.size()])
	# weld by position so two triangles that share a corner are one piece even if the exporter split the vertex
	var weld := {}
	parent.resize(verts.size())
	for i in verts.size(): parent[i] = i
	for i in verts.size():
		var k := "%.4f_%.4f_%.4f" % [verts[i].x, verts[i].y, verts[i].z]
		if weld.has(k): _union(i, int(weld[k]))
		else: weld[k] = i
	for t in tris:
		_union(t[0], t[1]); _union(t[1], t[2])
	var comp := {}
	for t in tris:
		var r := _find(t[0])
		if not comp.has(r): comp[r] = {"n": 0, "min": Vector3(999, 999, 999), "max": Vector3(-999, -999, -999), "vs": {}}
		var c = comp[r]
		for i in t:
			var key := str(i)
			if c["vs"].has(key): continue
			c["vs"][key] = 1
			c["n"] = int(c["n"]) + 1
			var p: Vector3 = verts[i]
			c["min"] = Vector3(minf(c["min"].x, p.x), minf(c["min"].y, p.y), minf(c["min"].z, p.z))
			c["max"] = Vector3(maxf(c["max"].x, p.x), maxf(c["max"].y, p.y), maxf(c["max"].z, p.z))
	# her boxes
	var j = JSON.parse_string(FileAccess.get_file_as_string(SPEC))
	var boxes: Array = j["et_house_1_int"]["boxes"]
	var rows := []
	for k in comp:
		var c = comp[k]
		if int(c["n"]) < 24: continue
		rows.append(c)
	rows.sort_custom(func(a, b): return a["min"].x < b["min"].x)
	var i2 := 0
	for c in rows:
		i2 += 1
		var top: float = c["max"].y
		var match_box := ""
		var match_top := 0.0
		for b in boxes:
			var bc: Array = b["center"]; var bs: Array = b["size"]
			var btop: float = float(bc[1]) + float(bs[1]) * 0.5
			var bx0: float = float(bc[0]) - float(bs[0]) * 0.5; var bx1: float = float(bc[0]) + float(bs[0]) * 0.5
			var bz0: float = float(bc[2]) - float(bs[2]) * 0.5; var bz1: float = float(bc[2]) + float(bs[2]) * 0.5
			if absf(btop - top) > 0.03: continue
			if bx1 < c["min"].x - 0.05 or bx0 > c["max"].x + 0.05: continue
			if bz1 < c["min"].z - 0.05 or bz0 > c["max"].z + 0.05: continue
			match_box = String(b.get("id", "?")); match_top = btop
		print("PIECE %2d n=%4d x[%6.2f..%6.2f] y[%5.2f..%5.2f] z[%6.2f..%6.2f] top=%.3f box=%s" % [
			i2, c["n"], c["min"].x, c["max"].x, c["min"].y, c["max"].y, c["min"].z, c["max"].z, top, match_box])
	quit()
