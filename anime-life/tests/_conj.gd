# THE ARRIVAL CONJUNCTION, RUN. Read-only instrument against a controller change on this branch: the climb now also
# ends when the body's own floor contact is on the tread it was climbing to and the body did not move that frame.
#  1 H5's failing step: does the conjunction end the climb, and does the WALK then carry the body the last 2 mm onto
#    the tread - the question the change lives or dies on. Final z is compared with the tread's own footprint.
#  2-4 the three negative controls, H2's working step and H1's stairs, as before.
#  5 the clean 1.20 m wall, its standing point validated by rays rather than assumed.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_conj.gd
extends SceneTree
const TREAD_TOP := 1.6250
const TREAD_Z := Vector2(-0.192, 0.0332)   # the 1.6250 tread's own footprint along the walk, from the route and the edge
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
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	# ---- 1. H5's failing step
	if not await _enter(m, "et_house_5_int"):
		print("CONJ H5 interior never built"); quit(1); return
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	var S5 := _route("et_house_5_int")
	var i6 := -1
	for k in S5.size():
		if absf(S5[k].y - 1.43) < 0.01: i6 = k; break
	p.teleport(org + S5[i6] + Vector3(0, 0.05, 0.20))
	var aim5: Vector3 = S5[mini(i6 + 6, S5.size() - 1)]
	p.yaw = atan2(-(aim5.x - S5[i6].x), -(aim5.z - S5[i6].z))
	for i: int in 25: await physics_frame
	var c0: int = int(p._climb_arrive_contact)
	var armed := false
	var disarmed_at := -1
	var how := ""
	Input.action_press("ui_up")
	for k: int in 100:
		await physics_frame
		if p._climbing and not armed:
			armed = true
			print("CONJ H5 ARMED f%02d y0 %.4f rise %.4f top %s" % [k, float(p._climb_y0), float(p._climb_rise), str(p._climb_top)])
		if armed and disarmed_at < 0 and not p._climbing:
			disarmed_at = k
			var by_contact: bool = int(p._climb_arrive_contact) > c0
			how = "BY THE CONTACT" if by_contact else ("BY THE HEIGHT TEST" if p.global_position.y >= float(p._climb_y0) + float(p._climb_rise) - 0.01 else "BY TIMEOUT")
			var g0: Vector3 = iv.to_local(p.global_position)
			print("CONJ H5 DISARMED f%02d %s at (%.4f,%.4f,%.4f)" % [k, how, g0.x, g0.y, g0.z])
		if disarmed_at >= 0 and k >= disarmed_at and k < disarmed_at + 30:
			var g1: Vector3 = iv.to_local(p.global_position)
			print("CONJ H5 after f%02d (%.4f,%.4f,%.4f) v(%.2f,%.2f) floor %s" % [k, g1.x, g1.y, g1.z, p.velocity.x, p.velocity.z, str(p.is_on_floor())])
	Input.action_release("ui_up")
	var ge: Vector3 = iv.to_local(p.global_position)
	var on_tread: bool = ge.y >= TREAD_TOP - 0.001
	var in_foot: bool = ge.z >= TREAD_Z.x and ge.z <= TREAD_Z.y
	print("CONJ H5 RESULT final (%.4f,%.4f,%.4f) on the 1.6250 tread %s, centre inside the tread footprint %s (z %.4f against %.4f..%.4f), disarmed %s" % [
		ge.x, ge.y, ge.z, str(on_tread), str(in_foot), ge.z, TREAD_Z.x, TREAD_Z.y, how])
	# ---- 2-4 the controls, in H5's ground floor
	var spot: Vector3 = org + Vector3(-2.2, 0.26, -0.6)
	p.teleport(spot + Vector3(0, 0.06, 0))
	p.yaw = 0.0
	for i: int in 20: await physics_frame
	var y0: float = p.global_position.y
	var a0: int = int(p._climb_arms); var l0: int = int(p._lifts)
	Input.action_press("ui_up")
	for i: int in 60: await physics_frame
	Input.action_release("ui_up")
	print("CONJ CTL 1 flat floor: y %.4f -> %.4f, lifts %d, arms %d" % [y0 - org.y, p.global_position.y - org.y, int(p._lifts) - l0, int(p._climb_arms) - a0])
	var w := _box(m, org + Vector3(-2.2, 0.26 + 0.60, -1.60), Vector3(4.0, 1.20, 0.30))
	for i: int in 4: await physics_frame
	p.teleport(spot + Vector3(0, 0.06, 0))
	p.yaw = 0.0
	for i: int in 20: await physics_frame
	var y1: float = p.global_position.y
	var a1: int = int(p._climb_arms); var l1: int = int(p._lifts)
	Input.action_press("ui_up")
	for i: int in 70: await physics_frame
	Input.action_release("ui_up")
	print("CONJ CTL 2 wall 1.20: y %.4f -> %.4f, lifts %d, arms %d" % [y1 - org.y, p.global_position.y - org.y, int(p._lifts) - l1, int(p._climb_arms) - a1])
	w.queue_free()
	for i: int in 4: await physics_frame
	var c := _box(m, org + Vector3(-2.2, 0.26 + 1.00 + 0.10, -1.60), Vector3(4.0, 0.20, 4.0))
	for i: int in 4: await physics_frame
	p.teleport(spot + Vector3(0, 0.06, 0))
	p.yaw = 0.0
	for i: int in 20: await physics_frame
	var y2: float = p.global_position.y
	var a2: int = int(p._climb_arms); var l2: int = int(p._lifts)
	Input.action_press("ui_up")
	for i: int in 70: await physics_frame
	Input.action_release("ui_up")
	print("CONJ CTL 3 ceiling 1.00: y %.4f -> %.4f, lifts %d, arms %d" % [y2 - org.y, p.global_position.y - org.y, int(p._lifts) - l2, int(p._climb_arms) - a2])
	c.queue_free()
	for i: int in 4: await physics_frame
	m.exit_interior()
	for i: int in 20: await process_frame
	# ---- H2's step
	if not await _enter(m, "et_house_2_int"):
		print("CONJ H2 interior never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	p.teleport(org + Vector3(1.40, 1.66, 0.30))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	var y3: float = p.global_position.y
	var l3: int = int(p._lifts); var a3: int = int(p._climb_arms)
	Input.action_press("ui_up")
	for i: int in 90: await physics_frame
	Input.action_release("ui_up")
	var g4: Vector3 = iv.to_local(p.global_position)
	print("CONJ CTL 4 H2 step: y %.4f -> %.4f at z %.4f, lifts %d, arms %d, %s" % [y3, g4.y, g4.z, int(p._lifts) - l3, int(p._climb_arms) - a3, "STEPPED" if g4.y > y3 + 0.05 else "STUCK"])
	m.exit_interior()
	for i: int in 20: await process_frame
	# ---- H1's stairs
	if not await _enter(m, "et_house_1_int"):
		print("CONJ H1 interior never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	var S := _route("et_house_1_int")
	var i5 := -1
	for k in S.size():
		if absf(S[k].y - 0.65) < 0.02: i5 = k; break
	p.teleport(org + S[i5] + Vector3(0, 0.05, 0))
	var aim: Vector3 = S[mini(i5 + 6, S.size() - 1)]
	p.yaw = atan2(-(aim.x - S[i5].x), -(aim.z - S[i5].z))
	for i: int in 25: await physics_frame
	var y4: float = p.global_position.y
	var l4: int = int(p._lifts); var a4: int = int(p._climb_arms); var cc4: int = int(p._climb_arrive_contact)
	Input.action_press("ui_up")
	for i: int in 150: await physics_frame
	Input.action_release("ui_up")
	var g5: Vector3 = iv.to_local(p.global_position)
	print("CONJ CTL 5 H1 stairs: y %.4f -> %.4f (x %.4f), lifts %d, arms %d, ended by contact %d, %s" % [
		y4, g5.y, g5.x, int(p._lifts) - l4, int(p._climb_arms) - a4, int(p._climb_arrive_contact) - cc4, "WALKED UP" if g5.y > y4 + 1.0 else "STOPPED"])
	quit(0)
