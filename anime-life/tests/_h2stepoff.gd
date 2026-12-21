# H2 STEP OFF. The route walk ends on the level-1 floor at 3.380; the top of the upper flight is 3.185. Whether a player
# who climbs can actually step from one to the other is the question this measures, and it is measured with the same
# controller the walk uses, not asserted from the riser spacing.
#
# Two steps, because H2 has two places where a player leaves a surface for a higher one:
#   A. the landing (1.8200) onto the first tread of the upper flight (2.0150)   - rise 0.1950
#   B. the top of the upper flight (3.1850) onto the level-1 floor (3.3800)     - rise 0.1950
# Both are the same 0.1950 the record states as riser_y, so a step-up that works on the flight must work here too. If it
# does not, the flight and the floor disagree and the top of the stairs is a ledge.
#
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_h2stepoff.gd
extends SceneTree
const KIND := "et_house_2_int"
const LANDING := Vector3(2.10, 1.90, -0.75)      # on the landing, one step short of the upper flight's first riser
const LANDING_TARGET := 2.0150
const TOP := Vector3(2.15, 3.19, 1.65)           # on the top tread of the upper flight
const FLOOR1 := 3.3800
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter(KIND, Vector3(0, 0, -40))
	for i: int in 60: await process_frame
	if m.interior == null:
		print("STEPOFF interior never built"); quit(1); return
	var p = m.player
	var iv: Node3D = m.interior
	var pl = p
	print("STEPOFF controller: step_max %.4f (record: capsule r 0.2679 h 1.5179, riser 0.1950)" % pl.step_max)
	# A. landing -> first tread of the upper flight
	p.teleport(iv.to_global(LANDING))
	for i: int in 20: await physics_frame
	var y0: float = p.global_position.y
	var l0: int = pl._lifts
	p.yaw = PI                      # face +z, up the flight
	Input.action_press("ui_up")
	var mx_a := 0.0
	var reached := false
	for k: int in 150:
		await physics_frame
		mx_a = maxf(mx_a, p.global_position.y)
		if p.is_on_floor() and p.global_position.y > LANDING_TARGET + 0.05: reached = true; break
	Input.action_release("ui_up")
	var y1: float = p.global_position.y
	print("STEPOFF A landing %.4f -> %.4f (first tread %.4f), rise %.4f, max %.4f, lifts %d, %s" % [y0, y1, LANDING_TARGET, y1 - y0, mx_a, pl._lifts - l0, "STEPPED" if reached else "DID NOT STEP"])
	# B. top of the upper flight -> level-1 floor
	p.teleport(iv.to_global(TOP))
	for i: int in 20: await physics_frame
	var y2: float = p.global_position.y
	var l1: int = pl._lifts
	p.yaw = PI
	Input.action_press("ui_up")
	var mx_b := 0.0
	var onfloor := 0
	for k: int in 200:
		await physics_frame
		mx_b = maxf(mx_b, p.global_position.y)
		if p.is_on_floor() and p.global_position.y > FLOOR1 - 0.02: onfloor += 1
		if onfloor > 10: break
	Input.action_release("ui_up")
	var y3: float = p.global_position.y
	var g3: Vector3 = iv.to_local(p.global_position)
	print("STEPOFF B settled_on %.4f (route says the top tread is 3.1850) -> %.4f (floor %.4f), rise %.4f, max %.4f, lifts %d, at room-local (%.4f,%.4f,%.4f)" % [y2, y3, FLOOR1, y3 - y2, mx_b, pl._lifts - l1, g3.x, g3.y, g3.z])
	var okb: bool = y3 > FLOOR1 - 0.02 and absf(y3 - FLOOR1) < 0.02 and pl._lifts - l1 == 0
	print("STEPOFF %s" % ("PASS" if okb else "FAIL"))
	quit(0 if okb else 1)
