# ARE THE UPPER-STOREY WALLS SOLID? One probe, same shape for every house, so the answers compare.
# From the room's centre, cast outward at four walls, at two heights per level, and straight down as a control (which
# must hit the floor at every level: an instrument that reports "nothing" everywhere has said nothing).
extends SceneTree

var frames := 0

func _process(_d: float) -> bool:
	frames += 1
	if frames > 40000:
		print("WATCHDOG"); quit(9)
	return false

func _initialize() -> void:
	Engine.max_physics_steps_per_frame = 1
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await physics_frame
	var ff
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	print("=== SHELL SOLIDITY PROBE ===")
	for kit in [0, 1, 3, 4]:
		ff._et_interior(kit)
		var specs: Dictionary = ff.et_specs()
		var key := ""
		for k in specs.keys():
			if String(k).begins_with("et_house_" + str(kit + 1) + "_"): key = String(k)
		if key == "":
			print("kit %d: no spec" % kit); continue
		var spec: Dictionary = specs[key]
		var it = load("res://world/interior.gd").new()
		it.position = Vector3(0, 0, 1400 + kit * 30)
		root.add_child(it)
		if not it.build(key, spec, {}):
			print("%s: BUILD FAILED" % key); continue
		for i: int in 5: await physics_frame
		var lv: Array = spec.get("levels_slab_top_y", [])
		var ex: Array = spec.get("extent_x", [-2.8, 2.8])
		var ez: Array = spec.get("extent_z", [-2.2, 2.2])
		var cx := (float(ex[0]) + float(ex[1])) * 0.5
		var cz := (float(ez[0]) + float(ez[1])) * 0.5
		if it.outer_shell != null:
			for b in it.outer_shell.find_children("*", "StaticBody3D", true, false):
				for cs2 in (b as Node).find_children("*", "CollisionShape3D", true, false):
					var sh = (cs2 as CollisionShape3D).shape
					if sh is ConcavePolygonShape3D:
						print("  shell shape: ConcavePolygonShape3D backface_collision=%s faces=%d" % [str((sh as ConcavePolygonShape3D).backface_collision), (sh as ConcavePolygonShape3D).get_faces().size() / 3])
		var sb := 0
		if it.outer_shell != null:
			for b in it.outer_shell.find_children("*", "StaticBody3D", true, false): sb += 1
		var sb2 := 0
		for b in it.shell.find_children("*", "StaticBody3D", true, false): sb2 += 1
		print("  collision bodies: shell %d, interior %d" % [sb, sb2])
		var sp: PhysicsDirectSpaceState3D = it.get_world_3d().direct_space_state
		var org: Vector3 = it.global_position   # ROOM LOCAL -> WORLD. Without this the rays are cast at the world origin.
		print("%s: shell %s | levels %s | extent x %.3f..%.3f z %.3f..%.3f" % [key, String(spec.get("shell_glb", "")).get_file(), str(lv), float(ex[0]), float(ex[1]), float(ez[0]), float(ez[1])])
		for li in lv.size():
			var base := float(lv[li])
			for hh in [1.0, 1.8]:
				var y := base + float(hh)
				var row := PackedStringArray()
				for d in [["+X", Vector3(1, 0, 0)], ["-X", Vector3(-1, 0, 0)], ["+Z", Vector3(0, 0, 1)], ["-Z", Vector3(0, 0, -1)]]:
					var dir: Vector3 = d[1]
					var from := org + Vector3(cx, y, cz)
					var q := PhysicsRayQueryParameters3D.create(from, from + dir * 8.0)
					var h: Dictionary = sp.intersect_ray(q)
					if h.is_empty(): row.append("%s none" % String(d[0]))
					else: row.append("%s %.2f" % [String(d[0]), from.distance_to(h.position as Vector3)])
				var qd := PhysicsRayQueryParameters3D.create(org + Vector3(cx, y, cz), org + Vector3(cx, y - 6.0, cz))
				var hd: Dictionary = sp.intersect_ray(qd)
				var down := "none" if hd.is_empty() else "%.2f" % (y - ((hd.position as Vector3) - org).y)
				print("  level %d (%.2f) at +%.1f: %s | down %s" % [li, base, float(hh), ", ".join(row), down])
		it.queue_free()
		for i: int in 3: await physics_frame
	quit(0)
