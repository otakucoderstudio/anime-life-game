extends SceneTree
func _wa(n: Node3D) -> Rect2:
	var r := Rect2(); var first := true
	for g in n.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.mesh == null: continue
		var a: AABB = mi.global_transform * mi.mesh.get_aabb()
		if a.size.y < 1.0: continue
		var rr := Rect2(a.position.x, a.position.z, a.size.x, a.size.z)
		if first: r = rr; first = false
		else: r = r.merge(rr)
	return r
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v4.json"))
	var lots := {}
	for l in map.lots: lots[str(l.id)] = l
	var items := []
	for n in m.find_children("L*_*", "Node3D", true, false):
		var id := String(n.name).get_slice("_", 0).substr(1)
		if not lots.has(id): continue
		items.append([id, _wa(n)])
	print("MODELS ", items.size())
	var bad := 0
	for it in items:
		var r: Rect2 = it[1]
		var own = lots[it[0]]
		var ownr := Rect2(own.x0, own.z0, own.x1 - own.x0, own.z1 - own.z0)
		var out := r.size.x * r.size.y - r.intersection(ownr).get_area()
		for l in map.lots:
			if str(l.id) == it[0]: continue
			var lr := Rect2(l.x0, l.z0, l.x1 - l.x0, l.z1 - l.z0)
			var a := r.intersection(lr).get_area()
			if a > 0.5:
				bad += 1
				print("OVL model L%s %s (%.1f..%.1f, %.1f..%.1f) hits lot %s %s area %.1f" % [it[0], own.name, r.position.x, r.end.x, r.position.y, r.end.y, l.id, l.name, a])
	print("TOTAL ", bad)
	quit()
