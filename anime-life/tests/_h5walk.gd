# H5: DOES A PLAYER ON FOOT GO DOWN THE SECOND OPENING? Not a geometry claim: a capsule is stood where a player would
# stand, at the level-2 opening the shipped record declares, and physics decides. The control is a capsule on finished
# floor outside that rectangle in the same run, which must stay up: an instrument that reports "fell" everywhere has
# said nothing.
extends SceneTree

var iv: Node3D
var z0 := 1400.0
var frames := 0

func _process(_d: float) -> bool:
	frames += 1
	if frames > 20000:
		print("WATCHDOG"); quit(9)
	return false

func _initialize() -> void:
	print("=== H5 WALK PROBE (start) ===")
	Engine.max_physics_steps_per_frame = 1
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 30: await physics_frame
	var ff
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	ff._et_interior(4)
	var spec: Dictionary = ff.et_specs()["et_house_5_int"]
	print("=== H5 WALK PROBE ===")
	print("record dir res://data/east_town_v293/  interior " + FileAccess.get_sha256("res://assets/models/easttown/interiors/et_house_5_int.glb"))
	print("record " + FileAccess.get_sha256("res://data/east_town_v293/et_house_5_int.json"))
	print("levels_slab_top_y " + str(spec.get("levels_slab_top_y", [])))
	var ops: Array = spec.get("level_openings", [])
	print("level_openings the shipped spec carries: %d" % ops.size())
	for o in ops:
		print("  level %s y %s x %s z %s" % [o.get("level"), o.get("y"), o.get("x"), o.get("z")])
	var it = load("res://world/interior.gd").new()
	it.position = Vector3(0, 0, 1400)
	root.add_child(it)
	if not it.build("et_house_5_int", spec, {}):
		print("BUILD FAILED"); quit(4); return
	iv = it
	z0 = iv.global_position.z
	for i: int in 8: await physics_frame

	# the second opening, from the shipped spec itself
	var o2: Dictionary = {}
	for o in ops:
		if int(o.get("level", -1)) == 2: o2 = o
	if o2.is_empty():
		print("NO LEVEL-2 OPENING IN THE SHIPPED SPEC"); quit(5); return
	var ox: Array = o2.x; var oz: Array = o2.z; var oy := float(o2.y)
	var cx := (float(ox[0]) + float(ox[1])) * 0.5
	var cz := (float(oz[0]) + float(oz[1])) * 0.5
	print("level-2 opening centre (%.4f, %.4f) at y %.4f, area %.4f m2" % [cx, cz, oy, (float(ox[1]) - float(ox[0])) * (float(oz[1]) - float(oz[0]))])

	# A 5 x 5 GRID OVER THE WHOLE OPENING. The centre landing on the flight says nothing about the corners: the flight
	# does not fill the rectangle, so the corners are where a fall-through would be. The control is one point on
	# finished floor outside the rectangle, in the same run, which must stand at 6.3800.
	var lowest := 999.0
	var ground := 0
	var rows := PackedStringArray()
	for iz in 5:
		var cells := PackedStringArray()
		for ix in 5:
			var px: float = lerp(float(ox[0]) + 0.09, float(ox[1]) - 0.09, float(ix) / 4.0)
			var pz: float = lerp(float(oz[0]) + 0.09, float(oz[1]) - 0.09, float(iz) / 4.0)
			var fin: float = await _drop(Vector3(px, oy + 0.40, pz), "grid %d,%d" % [ix, iz])
			var feet: float = fin - 0.7590
			lowest = minf(lowest, feet)
			if feet < 0.60: ground += 1
			cells.append("%.3f" % feet)
		rows.append("z row %d: %s" % [iz, ", ".join(cells)])
	var cc: float = await _drop(Vector3(-1.80, oy + 0.40, -0.60), "control on finished floor")
	print("GRID feet heights across the level-2 opening (y %.4f):" % oy)
	for r in rows: print("  " + r)
	print("GRID lowest feet %.4f over 25 points | points reaching the ground floor (feet below 0.60): %d | control feet %.4f" % [lowest, ground, cc - 0.7590])
	quit(0)

func _drop(at: Vector3, label: String) -> float:
	var b := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.2679; cap.height = 1.5179
	cs.shape = cap; b.add_child(cs)
	b.position = Vector3(at.x, at.y + 0.80, at.z)
	iv.add_child(b)
	for i: int in 10: await physics_frame
	var ys := PackedStringArray()
	for i: int in 90:
		b.velocity.y -= 9.8 * (1.0 / 60.0)
		b.move_and_slide()
		if i % 15 == 0: ys.append("%.3f" % b.global_position.y)
	print("  %s: start %.3f -> y trace %s -> final %.4f" % [label, at.y + 0.80, ", ".join(ys), b.global_position.y])
	var fin := b.global_position.y
	b.queue_free()
	return fin
