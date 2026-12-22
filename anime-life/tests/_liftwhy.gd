# WHY THE LIFT DOES NOT FINISH THE STEP. Read-only: it changes no file and it patches the player only in memory.
#  A  after the disarm, what the lift's own inputs are: _last_rise, _last_dest_free, _dest_reason, _floor_at(dest),
#     lifts, deferrals. climb_candidate is `floor_here and _last_rise > 0.005`, so the first two numbers decide it.
#  B  the same step again, with _last_rise cleared on each frame after the disarm: does the lift then take the
#     destination it has already computed, and does the body's z land inside the tread footprint (-0.1920..0.0332)?
#  C  the ceiling control, clean: a fresh interior, a longer settle after the slab is added, and the body's height
#     printed before the walk so a body that is not on a floor cannot be mistaken for a control.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_liftwhy.gd
extends SceneTree
const TREAD_TOP := 1.6250
const TREAD_Z := Vector2(-0.192, 0.0332)
func _route(room: String) -> Array:
	var f := FileAccess.open("res://data/east_town_v293/%s.json" % room, FileAccess.READ)
	if f == null: return []
	var d = JSON.parse_string(f.get_as_text())
	var out := []
	for s in d[room]["clear_path"]["route"]["samples"]:
		out.append(Vector3(float(s["x"]), float(s["y"]), float(s["z"])))
	return out
func _enter(m, room: String) -> bool:
	m.enter(room, Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	return m.interior != null
func _box(parent: Node, at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new(); sh.size = size
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	b.global_position = at
	return b
# the step from the 1.43 tread towards the 1.6250 one, from the same placement every other run used
func _place_step(m, p) -> void:
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	var S5 := _route("et_house_5_int")
	var i6 := -1
	for k in S5.size():
		if absf(S5[k].y - 1.43) < 0.01: i6 = k; break
	p.teleport(org + S5[i6] + Vector3(0, 0.05, 0.20))
	var aim5: Vector3 = S5[mini(i6 + 6, S5.size() - 1)]
	p.yaw = atan2(-(aim5.x - S5[i6].x), -(aim5.z - S5[i6].z))
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	# ---- A. the lift's own inputs after the disarm
	if not await _enter(m, "et_house_5_int"):
		print("LIFT H5 interior never built"); quit(1); return
	var iv: Node3D = m.interior
	_place_step(m, p)
	for i: int in 25: await physics_frame
	var armed := false
	Input.action_press("ui_up")
	for k: int in 40:
		await physics_frame
		if p._climbing: armed = true
		if armed and not p._climbing:
			var g: Vector3 = iv.to_local(p.global_position)
			print("LIFT A f%02d disarmed at (%.4f,%.4f,%.4f): _last_rise %.4f, _last_dest_free %s, reason %s, floor_at(dest) %s, lifts %d, deferrals %d, climbing %s" % [
				k, g.x, g.y, g.z, float(p._last_rise), str(p._last_dest_free), str(p._dest_reason),
				str(p._floor_at(p._last_dest)), int(p._lifts), int(p._lift_deferrals), str(p._climbing)])
			if k % 8 == 0 and k > 0:
				pass
	Input.action_release("ui_up")
	var ge: Vector3 = iv.to_local(p.global_position)
	print("LIFT A END (%.4f,%.4f,%.4f) lifts %d" % [ge.x, ge.y, ge.z, int(p._lifts)])
	# ---- B. the same step with _last_rise cleared after the disarm
	m.exit_interior()
	for i: int in 20: await process_frame
	if not await _enter(m, "et_house_5_int"):
		print("LIFT H5 interior never built (B)"); quit(1); return
	iv = m.interior
	_place_step(m, p)
	for i: int in 25: await physics_frame
	armed = false
	var cleared := false
	var l0: int = int(p._lifts)
	Input.action_press("ui_up")
	for k: int in 60:
		await physics_frame
		if p._climbing: armed = true
		if armed and not p._climbing:
			p._last_rise = 0.0
			if not cleared:
				cleared = true
				var g1: Vector3 = iv.to_local(p.global_position)
				print("LIFT B f%02d cleared _last_rise at (%.4f,%.4f,%.4f)" % [k, g1.x, g1.y, g1.z])
		if cleared and int(p._lifts) > l0:
			var g2: Vector3 = iv.to_local(p.global_position)
			print("LIFT B f%02d LIFT FIRED -> (%.4f,%.4f,%.4f)" % [k, g2.x, g2.y, g2.z])
			l0 = int(p._lifts)
	Input.action_release("ui_up")
	var ge2: Vector3 = iv.to_local(p.global_position)
	print("LIFT B RESULT final (%.4f,%.4f,%.4f) on the 1.6250 tread %s, centre inside the footprint %s, lifts %d" % [
		ge2.x, ge2.y, ge2.z, str(ge2.y >= TREAD_TOP - 0.001), str(ge2.z >= TREAD_Z.x and ge2.z <= TREAD_Z.y), int(p._lifts)])
	m.exit_interior()
	for i: int in 20: await process_frame
	# ---- C. the ceiling control, clean
	if not await _enter(m, "et_house_5_int"):
		print("LIFT H5 interior never built (C)"); quit(1); return
	iv = m.interior
	var org: Vector3 = iv.global_position
	var spot: Vector3 = org + Vector3(-2.2, 0.26, -0.6)
	# PLACE THE BODY FIRST, THEN THE SLAB ABOVE IT. The other order let the body settle on the world ground
	# plane at y 0.006 instead of the room floor at 0.26, which is not the control it claims to be.
	p.teleport(spot + Vector3(0, 0.06, 0))
	p.yaw = 0.0
	for i: int in 30: await physics_frame
	var yc: float = p.global_position.y - org.y
	var c := _box(m, Vector3(p.global_position.x, p.global_position.y + 1.00 + 0.10, p.global_position.z - 1.0), Vector3(4.0, 0.20, 4.0))
	for i: int in 10: await physics_frame
	print("LIFT C ceiling 1.00: body at y %.4f (floor is 0.2600), floor %s, slab underside %.4f above the body" % [yc, str(p.is_on_floor()), p.global_position.y - yc + 1.00])
	var lc: int = int(p._lifts); var ac: int = int(p._climb_arms)
	Input.action_press("ui_up")
	for i: int in 70: await physics_frame
	Input.action_release("ui_up")
	print("LIFT C ceiling 1.00: y %.4f -> %.4f, lifts %d, arms %d" % [yc, p.global_position.y - org.y, int(p._lifts) - lc, int(p._climb_arms) - ac])
	c.queue_free()
	quit(0)
