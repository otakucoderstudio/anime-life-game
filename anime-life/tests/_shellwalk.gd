# DOES THE SHELL'S ONE-SIDED COLLISION CHANGE WHAT A BODY DOES? Walk a capsule from inside the room at each of the four
# walls and report where it stops. Run it twice: with the shell shapes' backface_collision as the code sets it, and with
# it forced back to false, so the difference between the two runs IS the answer.
#   --nobf    force backface_collision = false on every shell shape before walking
extends SceneTree

var frames := 0

func _process(_d: float) -> bool:
	frames += 1
	if frames > 40000:
		print("WATCHDOG"); quit(9)
	return false

func _initialize() -> void:
	var nobf := false
	for a in OS.get_cmdline_user_args():
		if a == "--nobf": nobf = true
	Engine.max_physics_steps_per_frame = 1
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await physics_frame
	var ff
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	print("=== SHELL WALK PROBE (%s) ===" % ("backface forced OFF" if nobf else "backface as the code sets it"))
	for kit in [0, 1, 3, 4]:
		ff._et_interior(kit)
		var specs: Dictionary = ff.et_specs()
		var key := ""
		for k in specs.keys():
			if String(k).begins_with("et_house_" + str(kit + 1) + "_"): key = String(k)
		if key == "": continue
		var spec: Dictionary = specs[key]
		var it = load("res://world/interior.gd").new()
		it.position = Vector3(0, 0, 1400 + kit * 30)
		root.add_child(it)
		if not it.build(key, spec, {}): continue
		if nobf and it.outer_shell != null:
			for b in it.outer_shell.find_children("*", "StaticBody3D", true, false):
				for c2 in (b as Node).find_children("*", "CollisionShape3D", true, false):
					var sh = (c2 as CollisionShape3D).shape
					if sh is ConcavePolygonShape3D: (sh as ConcavePolygonShape3D).backface_collision = false
		for i: int in 5: await physics_frame
		var lv: Array = spec.get("levels_slab_top_y", [])
		var ex: Array = spec.get("extent_x", [-2.8, 2.8])
		var ez: Array = spec.get("extent_z", [-2.2, 2.2])
		var cx := (float(ex[0]) + float(ex[1])) * 0.5
		var cz := (float(ez[0]) + float(ez[1])) * 0.5
		var row := PackedStringArray()
		for li in lv.size():
			var y := float(lv[li]) + 0.90
			var cells := PackedStringArray()
			for d in [["+X", Vector3(1, 0, 0)], ["-X", Vector3(-1, 0, 0)], ["+Z", Vector3(0, 0, 1)], ["-Z", Vector3(0, 0, -1)]]:
				var dir: Vector3 = d[1]
				# START INSIDE THE ROOM, well clear of every wall, and assert it: the last probe of the day failed here.
				var start: Vector3 = it.global_position + Vector3(cx, y, cz)
				if absf(start.x - it.global_position.x) > 3.0 or absf(start.z - it.global_position.z) > 3.4:
					cells.append("%s BAD START" % String(d[0])); continue
				var b := CharacterBody3D.new()
				var cs := CollisionShape3D.new()
				var cap := CapsuleShape3D.new(); cap.radius = 0.2679; cap.height = 1.5179
				cs.shape = cap; b.add_child(cs)
				b.position = start
				root.add_child(b)
				for i2: int in 4: await physics_frame
				var s0 := b.global_position
				for i2: int in 90:
					b.velocity.x = dir.x * 1.4
					b.velocity.z = dir.z * 1.4
					b.velocity.y -= 9.8 * (1.0 / 60.0)
					b.move_and_slide()
				var moved := Vector2(b.global_position.x - s0.x, b.global_position.z - s0.z).length()
				var dy := b.global_position.y - s0.y
				cells.append("%s %.2f%s" % [String(d[0]), moved, "" if absf(dy) < 0.3 else " FELL%.2f" % dy])
				b.queue_free()
				for i2: int in 2: await physics_frame
			row.append("level %d: %s" % [li, ", ".join(cells)])
		print("%s | %s" % [key, " | ".join(row)])
		it.queue_free()
		for i: int in 3: await physics_frame
	quit(0)
