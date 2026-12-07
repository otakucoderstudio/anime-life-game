extends SceneTree
# DOES ANY CORNER POLE STAND WITHIN 3 m OF A BUILDING? The rule says a corner lamp must be 3 m clear of any door, and a door
# lives on a building face, so the test is a 3 m sphere around the pole that ignores the ground. Same corner positions the
# loader computes: 7.2 m diagonally out from each junction centre.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 30: await process_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var pts := {}
	var dj = JSON.parse_string(FileAccess.get_file_as_string("res://data/district.json"))
	var rr: Array = dj["roads"]
	for i in rr.size():
		for j in range(i + 1, rr.size()):
			var a1: Dictionary = rr[i]; var a2: Dictionary = rr[j]
			if String(a1["axis"]) == String(a2["axis"]): continue
			var rz: Dictionary = a1 if String(a1["axis"]) == "z" else a2
			var rx: Dictionary = a1 if String(a1["axis"]) == "x" else a2
			var zlo: float = minf(float(rz["from"]), float(rz["to"])); var zhi: float = maxf(float(rz["from"]), float(rz["to"]))
			var xlo: float = minf(float(rx["from"]), float(rx["to"])); var xhi: float = maxf(float(rx["from"]), float(rx["to"]))
			var jx := float(rz["at"]); var jz := float(rx["at"])
			if jx < xlo or jx > xhi or jz < zlo or jz > zhi: continue
			for sx in [1.0, -1.0]:
				for sz in [1.0, -1.0]:
					pts[Vector2(jx + sx * 7.197, jz + sz * 7.197)] = true
	for k in (load("res://world/roadfx.gd") as GDScript).corners():
		pts[Vector2(float(k[0]) + float(k[2]) * 7.197, float(k[1]) + float(k[3]) * 7.197)] = true
	var hers := []
	var tj = JSON.parse_string(FileAccess.get_file_as_string("res://data/lights_v2_town.json"))
	if typeof(tj) == TYPE_DICTIONARY and tj.has("designs"):
		for a in tj["designs"]:
			for r in tj["designs"][a]: hers.append(Vector2(float(r[0]), float(r[1])))
	var kept := []
	for p in pts:
		var skip := false
		for h in hers:
			if p.distance_to(h) <= 3.0: skip = true; break
		if not skip: kept.append(p)
	print("CORNERDOOR candidates=%d kept_after_her_rows=%d" % [pts.size(), kept.size()])
	var tested := 0; var worst := 99.0; var near_list := []
	for p in kept:
		tested += 1
		var best := 99.0
		for d in [Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,0,1), Vector3(0,0,-1), Vector3(1,0,1).normalized(), Vector3(-1,0,1).normalized(), Vector3(1,0,-1).normalized(), Vector3(-1,0,-1).normalized()]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 2.5, p.y), Vector3(p.x, 2.5, p.y) + d * 6.0)
			var hit := space.intersect_ray(q)
			if hit.size() == 0: continue
			var c = hit.get("collider")
			var nm := String(c.name) if c != null else "?"
			if nm.contains("Ground") or nm == "SeaWall": continue
			var dist: float = Vector3(p.x, 2.5, p.y).distance_to(hit.get("position"))
			if dist < best: best = dist
		if best < 3.0: near_list.append([best, p])
		worst = minf(worst, best)
	near_list.sort_custom(func(a, b): return a[0] < b[0])
	for e in near_list.slice(0, 8): print("CORNERDOOR near %.2f m at (%.1f,%.1f)" % [e[0], e[1].x, e[1].y])
	print("CORNERDOOR tested=%d within3m=%d closest_face=%.2f m" % [tested, near_list.size(), worst])

	quit()
