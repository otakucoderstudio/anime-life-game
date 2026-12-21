# FIVE CONTROLS FOR A CLIMB CHANGE, BEFORE AND AFTER. Each one prints a single line so the before/after pair is a diff,
# not an impression. None of them is H5: H5 is the case the change exists for and is measured separately.
#   1 flat floor   - a body walking a flat floor is never lifted and never arms
#   2 wall 1.20    - a body pressed into a 1.20 m wall is blocked, not lifted, and never arms
#   3 ceiling 1.00 - a body under a ceiling 1.00 m above the floor (its own height is 1.5179) is not lifted
#   4 H2's step    - the working tread step still takes, from the top tread onto the landing
#   5 H1's ramp    - the working ramp still walks, with zero lifts
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_climbctl.gd
extends SceneTree
func _route(room: String) -> Array:
	var f := FileAccess.open("res://data/east_town_v293/%s.json" % room, FileAccess.READ)
	if f == null: return []
	var d = JSON.parse_string(f.get_as_text())
	var out := []
	for s in d[room]["clear_path"]["route"]["samples"]:
		out.append(Vector3(float(s["x"]), float(s["y"]), float(s["z"])))
	return out
func _box(parent: Node, at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new(); sh.size = size
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	b.global_position = at
	return b
func _enter(m, room: String) -> bool:
	m.enter(room, Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	return m.interior != null
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	# --- 1, 2, 3 in H5's ground floor, where there is room to build a wall and a ceiling
	if not await _enter(m, "et_house_5_int"):
		print("CTL H5 interior never built"); quit(1); return
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	# 1. flat floor
	p.teleport(org + Vector3(-1.2, 0.40, 0.6))
	p.yaw = PI
	for i: int in 20: await physics_frame
	var y0: float = p.global_position.y
	var l0: int = p._lifts; var a0: int = p._climb_arms
	Input.action_press("ui_up")
	for i: int in 60: await physics_frame
	Input.action_release("ui_up")
	print("CTL 1 flat floor: y %.4f -> %.4f, lifts %d, arms %d" % [y0, p.global_position.y, int(p._lifts) - l0, int(p._climb_arms) - a0])
	# 2. wall 1.20
	var w := _box(m, org + Vector3(-1.2, 0.26 + 0.60, -1.6), Vector3(4.0, 1.20, 0.30))
	for i: int in 4: await physics_frame
	p.teleport(org + Vector3(-1.2, 0.40, 0.2))
	p.yaw = 0.0
	for i: int in 20: await physics_frame
	var y1: float = p.global_position.y
	var l1: int = p._lifts; var a1: int = p._climb_arms
	Input.action_press("ui_up")
	for i: int in 70: await physics_frame
	Input.action_release("ui_up")
	var g1: Vector3 = iv.to_local(p.global_position)
	print("CTL 2 wall 1.20: y %.4f -> %.4f at z %.4f, lifts %d, arms %d" % [y1, p.global_position.y, g1.z, int(p._lifts) - l1, int(p._climb_arms) - a1])
	w.queue_free()
	# 3. ceiling 1.00 above the floor
	var c := _box(m, org + Vector3(-1.2, 0.26 + 1.00 + 0.10, -1.6), Vector3(4.0, 0.20, 4.0))
	for i: int in 4: await physics_frame
	p.teleport(org + Vector3(-1.2, 0.40, 0.2))
	p.yaw = 0.0
	for i: int in 20: await physics_frame
	var y2: float = p.global_position.y
	var l2: int = p._lifts; var a2: int = p._climb_arms
	Input.action_press("ui_up")
	for i: int in 70: await physics_frame
	Input.action_release("ui_up")
	print("CTL 3 ceiling 1.00: y %.4f -> %.4f, lifts %d, arms %d" % [y2, p.global_position.y, int(p._lifts) - l2, int(p._climb_arms) - a2])
	c.queue_free()
	for i: int in 4: await physics_frame
	m.exit_interior()
	for i: int in 20: await process_frame
	# --- 4. H2's step
	if not await _enter(m, "et_house_2_int"):
		print("CTL H2 interior never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	p.teleport(org + Vector3(1.40, 1.70, -0.10))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	var y3: float = p.global_position.y
	var l3: int = p._lifts; var a3: int = p._climb_arms; var t3: int = p._climb_ticks
	Input.action_press("ui_up")
	for i: int in 60: await physics_frame
	Input.action_release("ui_up")
	var g4: Vector3 = iv.to_local(p.global_position)
	print("CTL 4 H2 step: y %.4f -> %.4f at z %.4f, lifts %d, arms %d, ticks %d %s" % [y3, g4.y, g4.z, int(p._lifts) - l3, int(p._climb_arms) - a3, int(p._climb_ticks), "STEPPED" if g4.y > y3 + 0.05 else "STUCK"])
	m.exit_interior()
	for i: int in 20: await process_frame
	# --- 5. H1's ramp
	if not await _enter(m, "et_house_1_int"):
		print("CTL H1 interior never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	var S := _route("et_house_1_int")
	var i5 := -1
	for k in S.size():
		if absf(S[k].y - 0.65) < 0.02: i5 = k; break
	if i5 < 0:
		print("CTL H1 no sample at y 0.65"); quit(1); return
	p.teleport(org + S[i5] + Vector3(0, 0.05, 0))
	var aim: Vector3 = S[mini(i5 + 6, S.size() - 1)]
	p.yaw = atan2(-(aim.x - S[i5].x), -(aim.z - S[i5].z))
	for i: int in 25: await physics_frame
	var y4: float = p.global_position.y
	var l4: int = p._lifts; var a4: int = p._climb_arms
	Input.action_press("ui_up")
	for i: int in 150: await physics_frame
	Input.action_release("ui_up")
	var g5: Vector3 = iv.to_local(p.global_position)
	print("CTL 5 H1 ramp: y %.4f -> %.4f (x %.4f), lifts %d, arms %d %s" % [y4, g5.y, g5.x, int(p._lifts) - l4, int(p._climb_arms) - a4, "WALKED UP" if g5.y > y4 + 1.0 else "STOPPED"])
	quit(0)
