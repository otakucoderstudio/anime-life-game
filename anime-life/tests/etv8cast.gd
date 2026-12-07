extends SceneTree
# WALK ACCEPTANCE for the level-1 stairwell, on the real player controller in the real room.
# Three runs: (1) ground floor, up the lower flight, across the landing, up the upper flight;
# (2) the landing's west and south edges at walking pace with no jump input; (3) the same with sprint.
# A run passes only if he never leaves the surface he is walking on.
var m: Node
var pl: CharacterBody3D
var stub: Stub
var org: Vector3

class Stub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	var base := Control.new()
	var knob := Control.new()
	var btn := Control.new()
	var sbtn := Control.new()
	var mbtn := Control.new()
	var pbtn := Control.new()
	var qbtn := Control.new()
	var sitbtn := Button.new()
	var slpbtn := Button.new()
	var dncbtn := Button.new()
	var vbtn := Button.new()
	var cbtn := Button.new()
	var obtn := Button.new()
	var obtn2 := Button.new()
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	pl = m.player
	org = m.interior.global_position
	if pl.touch == null:
		stub = Stub.new(); root.add_child(stub); pl.touch = stub
	else:
		stub = null
	pl.yaw = 0.0
	print("V8WALK touch node: %s" % ("stub" if stub != null else "the real touch UI"))
	print("V8WALK room org %.3f %.3f %.3f  capsule r %.4f h %.4f" % [org.x, org.y, org.z, 0.3 / 1.12, 1.7 / 1.12])
	for sb in pl.get_tree().root.find_children("*", "StaticBody3D", true, false):
		for cs in sb.get_children():
			if cs is CollisionShape3D and (cs as CollisionShape3D).shape is ConcavePolygonShape3D and String(sb.name).ends_with("_col"):
				var sh := (cs as CollisionShape3D).shape as ConcavePolygonShape3D
				print("SHELLCOL %s backface %s faces %d" % [sb.name, str(sh.backface_collision), sh.get_faces().size()])
	for q in [Vector3(1.4007, 4.60, 1.4675), Vector3(1.4000, 4.60, 0.5319), Vector3(1.4000, 4.60, -0.1088), Vector3(1.4000, 4.60, 0.2640), Vector3(1.4000, 4.60, -0.3767)]:
		var from: Vector3 = org + q
		var to: Vector3 = org + Vector3(q.x, 0.30, q.z)
		var pq := PhysicsRayQueryParameters3D.create(from, to)
		var hh: Dictionary = pl.get_world_3d().direct_space_state.intersect_ray(pq)
		if hh.is_empty():
			print("CAST from (%.4f, %.4f, %.4f) no hit" % [q.x, q.y, q.z])
		else:
			print("CAST x %.4f z %.4f surface %.4f node %s tri %d normal %s" % [q.x, q.z, hh.position.y - org.y, str(hh.collider.name), int(hh.get("face_index", -1)), str(hh.normal)])
	await _run1()
	await _edges(false, "run2 walk")
	await _edges(true, "run3 sprint")
	print("V8WALK done")
	quit()

func _floor_under() -> float:
	var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, 0.2, 0), pl.global_position + Vector3(0, -6, 0))
	q.exclude = [pl.get_rid()]
	var h := pl.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y - org.y if not h.is_empty() else -99.0

func _drive(v: Vector2, sp: bool) -> void:
	if stub != null:
		stub.move = v; stub.sprint = sp
	else:
		pl.touch.move = v; pl.touch.sprint = sp

func _step_to(wp: Vector3, max_frames: int) -> bool:
	var target := org + wp
	for i in max_frames:
		var d := target - pl.global_position
		d.y = 0.0
		if d.length() < 0.12:
			_drive(Vector2.ZERO, false)
			for k in 6: await physics_frame
			return true
		d = d.normalized()
		_drive(Vector2(d.x, d.z), false)
		await physics_frame
	_drive(Vector2.ZERO, false)
	return false

func _run1() -> void:
	pl.teleport(org + Vector3(1.40, 0.34, 2.60)); pl.yaw = 0.0
	for i in 20: await physics_frame
	print("V8WALK run1 start: feet %.4f floor %.4f" % [pl.global_position.y - org.y, _floor_under()])
	# The whole stairwell, climbed in one run: ground floor, lower flight, landing, upper flight, level 1.
	# A waypoint counts as reached only when the feet land on the surface named beside it.
	var wps := [Vector3(1.40, 0, 2.20), Vector3(1.40, 0, 1.50), Vector3(1.40, 0, 0.60), Vector3(1.40, 0, -0.20),
		Vector3(2.30, 0, -0.75), Vector3(2.30, 0, -0.30), Vector3(2.30, 0, 0.00), Vector3(2.30, 0, 0.60),
		Vector3(2.30, 0, 1.20), Vector3(2.30, 0, 1.50), Vector3(2.30, 0, 1.80), Vector3(2.30, 0, 2.10)]
	var surf := ["ground floor", "lower ramp", "lower ramp", "top tread 1.6250",
		"landing 1.8200", "landing 1.8200", "upper tread 2.2100", "upper tread 2.6000",
		"upper tread 2.9900", "upper tread 3.1850", "upper flat 3.1850", "level 1 floor 3.3800"]
	var exp := [0.2600, 0.6278, 1.1981, 1.6250, 1.8200, 1.8200, 2.2100, 2.6000, 2.9900, 3.1850, 3.1850, 3.3800]
	var fell := false; var where := ""
	for i in wps.size():
		var ok := await _step_to(wps[i], 300)
		var feet := pl.global_position.y - org.y
		var fl := _floor_under()
		var land: bool = ok and absf(feet - float(exp[i])) <= 0.0200
		print("V8WALK run1 wp%d %s feet %.4f on %s expected %.4f reach %s land %s" % [i, str(wps[i]), feet, surf[i], float(exp[i]), str(ok), str(land)])
		if feet < fl - 0.45 and fl > -50.0:
			fell = true; where = "wp%d at x %.3f z %.3f" % [i, pl.global_position.x - org.x, pl.global_position.z - org.z]
			break
	print("V8WALK run1 %s%s" % ["FELL " if fell else "PASS", where])

func _edges(sprint: bool, tag: String) -> void:
	var cases := [
		{"n": "west edge", "at": Vector3(1.20, 1.86, -0.75), "push": Vector2(-1, 0), "lim": Vector2(0.95, 0.0), "axis": "x"},
		{"n": "south edge", "at": Vector3(2.30, 1.86, -0.90), "push": Vector2(0, -1), "lim": Vector2(0.0, -1.20), "axis": "z"},
	]
	for c in cases:
		pl.teleport(org + c["at"]); pl.yaw = 0.0
		for i in 12: await physics_frame
		_drive(c["push"], sprint)
		var minc := 1e9; var minfeet := 1e9
		for i in 150:
			await physics_frame
			var p := pl.global_position - org
			minc = minf(minc, p.x if c["axis"] == "x" else p.z)
			minfeet = minf(minfeet, p.y)
		_drive(Vector2.ZERO, false)
		for i in 10: await physics_frame
		var p := pl.global_position - org
		var held: bool = (p.x >= 0.90) if c["axis"] == "x" else (p.z >= -1.25)
		var floor_here := _floor_under()
		print("V8WALK %s %-10s end x %.3f z %.3f feet %.4f floor %.4f min %s %.3f min feet %.4f barrier top 4.3800 = %.4f above the floor he stood on  %s" % [tag, c["n"], p.x, p.z, p.y, floor_here, c["axis"], minc, minfeet, 4.38 - 1.82, "PASS" if (held and minfeet > 1.5) else "FAIL"])
