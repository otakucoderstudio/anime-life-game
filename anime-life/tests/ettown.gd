extends SceneTree
# EAST TOWN, MEASURED FROM THE BUILT SCENE. Every kit instance with its world bounds from the mesh itself, then every
# overlap between two instances of the wide kits - bounds against bounds, not lot rectangles against lot rectangles.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	var insts := []
	for ch in m.find_children("Houses_*", "MultiMeshInstance3D", true, false):
		var nm := String(ch.name)
		if not nm.contains("_et_"): continue
		var kit := int(nm.get_slice("_et_", 1))
		var mm: MultiMesh = (ch as MultiMeshInstance3D).multimesh
		var ab: AABB = mm.mesh.get_aabb()
		for i in mm.instance_count:
			var xf: Transform3D = (ch as MultiMeshInstance3D).global_transform * mm.get_instance_transform(i)
			var w: AABB = xf * ab
			insts.append({"kit": kit, "pos": w.get_center(), "size": w.size, "aabb": w})
	var wide := [0, 1, 3, 4]
	var per := {}
	for e in insts: per[e["kit"]] = int(per.get(e["kit"], 0)) + 1
	print("ETTOWN instances=%d" % insts.size())
	var ks := per.keys(); ks.sort()
	for k in ks:
		var ex: AABB = insts.filter(func(e): return e["kit"] == k)[0]["aabb"]
		print("ETTOWN kit%d count=%d size=(%.2f,%.2f) wide=%s" % [k, per[k], ex.size.x, ex.size.z, str(wide.has(k))])
	# overlaps among wide kits
	var pairs := 0; var worst := 0.0; var worst_at := ""
	var ws := insts.filter(func(e): return wide.has(e["kit"]))
	for i in ws.size():
		for j in range(i + 1, ws.size()):
			var a: AABB = ws[i]["aabb"]; var b: AABB = ws[j]["aabb"]
			var ox: float = minf(a.position.x + a.size.x, b.position.x + b.size.x) - maxf(a.position.x, b.position.x)
			var oz: float = minf(a.position.z + a.size.z, b.position.z + b.size.z) - maxf(a.position.z, b.position.z)
			if ox > 0.01 and oz > 0.01:
				pairs += 1
				var d: float = minf(ox, oz)
				if d > worst:
					worst = d; worst_at = "(%.2f,%.2f) kit%d vs (%.2f,%.2f) kit%d" % [ws[i]["pos"].x, ws[i]["pos"].z, ws[i]["kit"], ws[j]["pos"].x, ws[j]["pos"].z, ws[j]["kit"]]
	print("ETTOWN wide_instances=%d overlapping_pairs=%d deepest=%.2f m %s" % [ws.size(), pairs, worst, worst_at])
	quit()
