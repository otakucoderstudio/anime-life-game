# WHAT ARE THE 80 SHAPES ON THE DISTRICT BODY? Classified by function - thin flat, tall thin, bulky box - and by whether
# their centre sits inside an East Town lot footprint. Anything the classifier cannot place is printed as UNKNOWN and is
# not counted as removable.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	var ff = m.get_node_or_null("FarField")
	var lots: Array = []
	for d in ff.et_enter_doors:
		var o: Array = d["org"]
		lots.append(Vector2(float(o[0]), float(o[2])))
	print("SHAPES east town lot records: %d" % lots.size())
	var body: Node = null
	for n in m.find_children("*", "StaticBody3D", true, false):
		if str(n.name).begins_with("@StaticBody3D@2192"): body = n; break
	var cat := {"floor":0, "wall":0, "bulky":0, "unknown":0}
	var in_lot := {"floor":0, "wall":0, "bulky":0, "unknown":0}
	var unknowns: Array = []
	var total := 0
	for c in body.get_children():
		if not (c is CollisionShape3D): continue
		var cs := c as CollisionShape3D
		if not (cs.shape is BoxShape3D): continue
		total += 1
		var h := (cs.shape as BoxShape3D).size * 0.5
		var b := cs.global_transform.basis
		var lo := Vector3(1e9,1e9,1e9); var hi := Vector3(-1e9,-1e9,-1e9)
		for sx in [-1.0,1.0]:
			for sy in [-1.0,1.0]:
				for sz in [-1.0,1.0]:
					var w: Vector3 = cs.global_position + b.x*(h.x*sx) + b.y*(h.y*sy) + b.z*(h.z*sz)
					lo = lo.min(w); hi = hi.max(w)
		var sx2 := hi.x-lo.x; var sy2 := hi.y-lo.y; var sz2 := hi.z-lo.z
		var k := "unknown"
		if sy2 <= 0.45 and minf(sx2, sz2) >= 1.0: k = "floor"
		elif (minf(sx2, sz2) <= 0.55 and sy2 >= 1.5): k = "wall"
		elif sx2 >= 1.5 and sz2 >= 1.5 and sy2 >= 1.5: k = "bulky"
		cat[k] += 1
		var mid := Vector2((lo.x+hi.x)*0.5, (lo.z+hi.z)*0.5)
		var near := false
		for L in lots:
			if abs(mid.x - L.x) <= 4.5 and abs(mid.y - L.y) <= 4.5: near = true; break
		if near: in_lot[k] += 1
		if k == "unknown" and unknowns.size() < 8:
			unknowns.append("x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f near_lot=%s" % [lo.x,hi.x,lo.y,hi.y,lo.z,hi.z,str(near)])
	print("SHAPES %d box shapes on the body" % total)
	for k in ["floor","wall","bulky","unknown"]:
		print("SHAPES   %-8s %3d   of which inside an East Town lot: %3d" % [k, cat[k], in_lot[k]])
	for u in unknowns:
		print("SHAPES   UNKNOWN %s" % u)
	quit()
