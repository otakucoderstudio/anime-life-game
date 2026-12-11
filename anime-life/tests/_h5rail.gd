# H5: IS THERE ANYTHING BETWEEN A PLAYER ON THE LEVEL-2 FLOOR AND THE 2.27 m DROP INTO THE STAIRWELL?
# Not a geometry query: a capsule is walked at walking pace from finished floor toward each edge of the level-2 opening
# and physics decides whether it goes over. Control: the same walk on a direction with no opening at all, which must
# travel its full distance, so a "stopped" everywhere cannot be a stuck body.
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
	Engine.max_physics_steps_per_frame = 1
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 30: await physics_frame
	var ff
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	ff._et_interior(4)
	var spec: Dictionary = ff.et_specs()["et_house_5_int"]
	var it = load("res://world/interior.gd").new()
	it.position = Vector3(0, 0, 1400)
	root.add_child(it)
	if not it.build("et_house_5_int", spec, {}):
		print("BUILD FAILED"); quit(4); return
	iv = it
	z0 = iv.global_position.z
	for i: int in 8: await physics_frame
	var ops: Array = spec.get("level_openings", [])
	var o2: Dictionary = {}
	for o in ops:
		if int(o.get("level", -1)) == 2: o2 = o
	var ox: Array = o2.x; var oz: Array = o2.z; var oy := float(o2.y)
	print("=== H5 RAIL PROBE ===")
	print("opening level 2: x %.4f..%.4f z %.4f..%.4f at y %.4f" % [float(ox[0]), float(ox[1]), float(oz[0]), float(oz[1]), oy])
	var cx := (float(ox[0]) + float(ox[1])) * 0.5
	var cz := (float(oz[0]) + float(oz[1])) * 0.5
	# each edge: start 0.90 m back on finished floor, walk straight at the edge at 1.4 m/s for 2 s
	await _walk(Vector3(cx, 0, float(oz[0]) - 0.90), Vector3(0, 0, 1), "south edge (z %.3f)" % float(oz[0]), float(oz[0]))
	await _walk(Vector3(cx, 0, float(oz[1]) + 0.90), Vector3(0, 0, -1), "north edge (z %.3f)" % float(oz[1]), float(oz[1]))
	await _walk(Vector3(float(ox[0]) - 0.90, 0, cz), Vector3(1, 0, 0), "west edge (x %.3f)" % float(ox[0]), float(ox[0]))
	await _walk(Vector3(float(ox[1]) + 0.90, 0, cz), Vector3(-1, 0, 0), "east edge (x %.3f)" % float(ox[1]), float(ox[1]))
	# CONTROL: same walk on the finished floor toward the back wall, which must travel the full 2 s and stop on a wall
	await _walk(Vector3(-1.80, 0, 0.60), Vector3(0, 0, -1), "control toward the room's own wall", -99.0)
	quit(0)

# Walk from `from` in direction `dir`. `edge` is the coordinate of the opening edge the walk is aimed at; the report says
# how far short of it the body stopped, and whether the feet ever went below the floor.
func _walk(from: Vector3, dir: Vector3, label: String, edge: float) -> void:
	var b := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.2679; cap.height = 1.5179
	cs.shape = cap; b.add_child(cs)
	b.position = Vector3(from.x, 6.38 + 0.7600, from.z)
	iv.add_child(b)
	for i: int in 6: await physics_frame
	var start := b.global_position
	var lowest := start.y
	for i: int in 120:
		b.velocity.x = dir.x * 1.4
		b.velocity.z = dir.z * 1.4
		b.velocity.y -= 9.8 * (1.0 / 60.0)
		b.move_and_slide()
		lowest = minf(lowest, b.global_position.y)
	var fin := b.global_position
	var travelled := Vector2(fin.x - start.x, fin.z - start.z).length()
	var fl := Vector3(fin.x, fin.y, fin.z - z0)   # room-local, so the edge coordinates mean something
	var over := lowest - 0.7590 < 6.38 - 0.10
	var short := "n/a"
	if edge > -90.0:
		# how far short of the edge the body's own front face stopped
		var front: float = fl.z + 0.2679 if dir.z > 0 else (fl.z - 0.2679 if dir.z < 0 else (fl.x + 0.2679 if dir.x > 0 else fl.x - 0.2679))
		short = "%.4f" % (absf(edge - front))
	print("  %-34s travelled %.3f m, feet lowest %.4f, final (%.3f, %.3f) -> %s, front face short of edge by %s" % [
		label, travelled, lowest - 0.7590, fl.x, fl.z, "WENT OVER" if over else "stopped", short])
	b.queue_free()
