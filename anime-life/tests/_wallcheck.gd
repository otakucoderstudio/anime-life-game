# DOES ANYBODY WALK THROUGH A WALL WHILE OUT OF SIGHT? With walking now running out to 140 m, a resident far from the
# camera keeps moving where nobody can watch him. This samples every resident's position against the map's own lot
# rectangles and counts frames where a walking body is inside a building footprint.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 120: await physics_frame
	var rj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v4.json"))
	var rects: Array = []
	for l in rj.get("lots", []):
		rects.append([float(l.x0), float(l.x1), float(l.z0), float(l.z1), String(l.get("name", ""))])
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null:
		print("WALLCHECK no Pedestrians"); quit(1); return
	var bad := 0; var samples := 0; var worst := ""
	for f in 3600:
		await physics_frame
		if f % 5 != 0: continue
		for p in ped.peds:
			if bool(p.get("inside", false)): continue
			var ch: Node3D = p.node
			var x: float = ch.global_position.x; var z: float = ch.global_position.z
			for r in rects:
				# 0.35 m inset: a body's capsule edge may legitimately touch a facade
				if x > float(r[0]) + 0.35 and x < float(r[1]) - 0.35 and z > float(r[2]) + 0.35 and z < float(r[3]) - 0.35:
					bad += 1
					if worst == "": worst = "slot %d at (%.2f, %.2f) inside %s" % [int(p.slot), x, z, String(r[4])]
					break
			samples += 1
	print("WALLCHECK samples=%d inside_a_lot=%d first=%s" % [samples, bad, worst])
	quit(0)
