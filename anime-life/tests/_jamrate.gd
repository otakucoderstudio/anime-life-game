# HOW OFTEN DOES THE DOORWAY JAM, at which lateral offsets? Ten identical pushes per offset, one scene load.
#   LOT=G2 xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_jamrate.gd
#
# THIS IS THE REGRESSION TEST FOR THE THRESHOLD. It asserts, and it exits non-zero when an assertion fails:
#   ASSERTED THROUGH: 0.20, 0.25, 0.30 - all ten pushes must pass. If any of these ever blocks, this harness goes red.
#   ASSERTED BLOCKED: 0.45 - no push may pass.
#   RECORDED ONLY, NEVER ASSERTED: 0.40.
# WHY 0.40 IS NOT A PASS CRITERION, in numbers: the opening is 0.980 m and the capsule is 0.536 m wide, so the clean
# lateral band is (0.980 - 0.536) / 2 = 0.222 m. At 0.40 m off centre there is 0.40 - 0.222 = 0.178 m of the capsule
# inside the jamb, which is correct door-frame behaviour, not a defect. The outcome there also moves with physics rate
# (blocked at 60 Hz, through at 30 and 20 Hz) and with world content (through in a one-lot world, blocked in a
# three-lot world), so asserting it in either direction would assert something that is not a property of the door.
# THE FULL MATRIX is this harness run six times: the one-lot world and the three-lot world, each at PTPS=60, 30 and 20.
extends SceneTree
var LOT := "G2"
const FRAMES := 95
var m
var p
var dr := {}

func _push(lateral: float) -> Dictionary:
	var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var ret := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
	var outward: Vector3 = (ret - door).normalized()
	var tangent := Vector3(-outward.z, 0.0, outward.x)
	var base := ret + tangent * lateral + Vector3(0, 0.1, 0)
	p.teleport(base)
	for i: int in 6: await process_frame
	var aim := door + tangent * lateral
	var d: Vector3 = aim - Vector3(base.x, 0.0, base.z)
	p.yaw = atan2(-d.x, -d.z)
	Input.action_press("ui_up")
	var zmax := -1e9
	for i: int in FRAMES:
		await physics_frame
		zmax = maxf(zmax, p.global_position.z)
	Input.action_release("ui_up")
	var contacts := []
	for k in p.get_slide_collision_count():
		var c: KinematicCollision3D = p.get_slide_collision(k)
		var col: Object = c.get_collider()
		contacts.append("%s n(%.2f,%.2f,%.2f) at(%.3f,%.3f,%.3f)" % [String((col as Node).name) if col is Node else "null", c.get_normal().x, c.get_normal().y, c.get_normal().z, c.get_position().x, c.get_position().y, c.get_position().z])
	return {"through": zmax > door.z + 0.60, "zmax": zmax, "feet": p.global_position.y, "contacts": contacts}

func _initialize() -> void:
	var ptps := OS.get_environment("PTPS")
	if ptps != "": Engine.physics_ticks_per_second = int(ptps); print("JAM physics ticks %s" % ptps)
	var e := OS.get_environment("LOT")
	if e != "": LOT = e
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 45: await process_frame
	for d in m.doors:
		if String(d.get("lot", "")) == LOT: dr = d; break
	p = m.player
	m.set_physics_process(false)
	m.district.leaf_slide(LOT, true)
	for i: int in 30: await process_frame
	var bad := 0
	for lateral in [0.20, 0.25, 0.30, 0.40, 0.45]:
		var ok := 0
		var first_fail := {}
		for r in 10:
			var res: Dictionary = await _push(lateral)
			if res.through: ok += 1
			elif first_fail.is_empty(): first_fail = res
		var line := "JAM %s lateral %.2f: %d/10 through" % [LOT, lateral, ok]
		if not first_fail.is_empty():
			line += " | first failure zmax %.4f feet %.4f | %s" % [first_fail.zmax, first_fail.feet, str(first_fail.contacts)]
		# the criteria, and only the criteria: 0.20/0.25/0.30 must all pass, 0.45 must not pass, 0.40 is recorded.
		var verdict := "RECORDED"
		if lateral in [0.20, 0.25, 0.30]:
			verdict = "OK" if ok == 10 else "REGRESSION"
			if ok != 10: bad += 1
		elif lateral == 0.45:
			verdict = "OK" if ok == 0 else "REGRESSION"
			if ok != 0: bad += 1
		print("%s -> %s" % [line, verdict])
	print("JAM %s %s" % [LOT, "PASS" if bad == 0 else "FAIL (%d offsets off criterion)" % bad])
	quit(0 if bad == 0 else 2)
