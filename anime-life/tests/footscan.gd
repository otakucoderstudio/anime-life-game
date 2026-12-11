extends SceneTree
# Footprint scan: world AABB of every placed model (mesh nodes + multimesh instances) against road asphalt rects. Prints offenders grouped by node path.
var rects := []
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var d1: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v7.json"))
	var mg := float(OS.get_environment("MARGIN")); var hw: float = float(d1.road_w) * 0.5 + mg
	for r in d1.roads:
		var a := minf(float(r.a), float(r.b)); var b := maxf(float(r.a), float(r.b)); var c: float = r.c
		rects.append([r.name, (c - hw) if r.axis == "z" else a, (c + hw) if r.axis == "z" else b, a if r.axis == "z" else (c - hw), b if r.axis == "z" else (c + hw)])
	var d2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/district.json"))
	var hw2: float = float(d2.road_width) * 0.5 + mg
	for r in d2.roads:
		var a := minf(float(r.from), float(r.to)); var b := maxf(float(r.from), float(r.to)); var c: float = r.at
		rects.append(["core:" + str(r.name), (c - hw2) if r.axis == "z" else a, (c + hw2) if r.axis == "z" else b, a if r.axis == "z" else (c - hw2), b if r.axis == "z" else (c + hw2)])
	var hits := {}
	_walk(m, hits)
	var keys := hits.keys(); keys.sort()
	for k in keys:
		var h: Array = hits[k]
		print("HIT %s n=%d e.g. %s" % [k, h.size(), str(h[0])])
	print("rects=", rects.size(), " groups=", keys.size())
	quit()
func _test(path: String, nm: String, bb: AABB, hits: Dictionary) -> void:
	if bb.size.y < 1.5 or bb.size.x > 400.0 or bb.size.z > 400.0: return
	if bb.position.y > 6.0 and bb.size.y < 3.0: return
	var x0 := bb.position.x + 0.15; var x1 := bb.end.x - 0.15; var z0 := bb.position.z + 0.15; var z1 := bb.end.z - 0.15
	for r in rects:
		var ox := minf(x1, r[2]) - maxf(x0, r[1]); var oz := minf(z1, r[4]) - maxf(z0, r[3])
		if ox > 0.3 and oz > 0.3:
			var key := "%s | %s" % [path, r[0]]
			if not hits.has(key): hits[key] = []
			hits[key].append([nm, snappedf(bb.position.x, 0.1), snappedf(bb.position.z, 0.1), snappedf(bb.size.x, 0.1), snappedf(bb.size.y, 0.1), snappedf(bb.size.z, 0.1), snappedf(ox, 0.1), snappedf(oz, 0.1)])
func _walk(n: Node, hits: Dictionary) -> void:
	var nm := String(n.name)
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).is_visible_in_tree():
		var mi := n as MeshInstance3D
		_test(_gp(n), nm, mi.global_transform * mi.mesh.get_aabb(), hits)
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null and (n as MultiMeshInstance3D).multimesh.mesh != null:
		var mm := (n as MultiMeshInstance3D).multimesh
		var ab := mm.mesh.get_aabb()
		for i in mm.instance_count: _test(_gp(n), nm + "#" + str(i), (n as Node3D).global_transform * mm.get_instance_transform(i) * ab, hits)
	for c in n.get_children(): _walk(c, hits)
func _gp(n: Node) -> String:
	var s := String(n.name)
	var p := n.get_parent()
	if p != null and p.get_parent() != null and p.get_parent() != root: s = String(p.name) + "/" + s
	# strip trailing digits to group
	var rx := RegEx.new(); rx.compile("[0-9_@]+$"); return rx.sub(s, "", true)
