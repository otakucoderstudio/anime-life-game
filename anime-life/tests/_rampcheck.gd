# TWO QUESTIONS, READ-ONLY.
#  1 THE 1.20 m WALL, in the controller's own numbers: every arm prints the rise it armed with, its destination
#    and the face distance, so "max(0, face_d - radius) is 0 at a wall" can be judged on an armed climb rather
#    than on a face the instrument picked.
#  2 H1, RAMP OR STAIRCASE: the floor normal on every frame of the walk, printed wherever it is more than 5 deg
#    off vertical. A staircase reads 0.0 on every tread; a ramp collider reads its own angle for the whole run.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_rampcheck.gd
extends SceneTree
const CAP := 0.22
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
func _face(p, dir: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var rad: float = 0.2679
	if p._cs != null and p._cs.shape is CapsuleShape3D: rad = (p._cs.shape as CapsuleShape3D).radius
	var span: float = maxf(CAP - 0.02, 0.06) - 0.06
	var nsamp: int = int(ceil(span / 0.0800)) + 1
	var best: Dictionary = {}
	var best_d := INF
	for si in nsamp:
		var hh: float = 0.06
		if nsamp > 1: hh = 0.06 + span * float(si) / float(nsamp - 1)
		var from: Vector3 = p.global_position + Vector3(0, hh, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * (rad + 0.06))
		q.exclude = [p.get_rid()]
		var h := space.intersect_ray(q)
		if h.is_empty(): continue
		var dd: float = (Vector3(h.position.x, 0.0, h.position.z) - Vector3(p.global_position.x, 0.0, p.global_position.z)).dot(dir)
		if dd < best_d:
			best_d = dd; best = h
	if best.is_empty(): return {"hit": false}
	return {"hit": true, "d": best_d, "n": best.normal, "ang": rad_to_deg((best.normal as Vector3).angle_to(Vector3.UP))}
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	# ---- 1. the wall
	if not await _enter(m, "et_house_5_int"):
		print("RC H5 interior never built"); quit(1); return
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	var w := _box(m, org + Vector3(-1.2, 0.26 + 0.60, -1.6), Vector3(4.0, 1.20, 0.30))
	for i: int in 4: await physics_frame
	p.teleport(org + Vector3(-1.2, 0.40, 0.2))
	p.yaw = 0.0
	for i: int in 20: await physics_frame
	print("RC WALL placed (%.4f,%.4f,%.4f) floor %s" % [iv.to_local(p.global_position).x, iv.to_local(p.global_position).y, iv.to_local(p.global_position).z, str(p.is_on_floor())])
	var last: int = int(p._climb_arms)
	var y0: float = p.global_position.y
	Input.action_press("ui_up")
	for k: int in 70:
		await physics_frame
		if int(p._climb_arms) > last:
			last = int(p._climb_arms)
			var g: Vector3 = iv.to_local(p.global_position)
			var f: Dictionary = _face(p, p._climb_dir)
			var ld: Vector3 = iv.to_local(p._last_dest)
			print("RC WALL ARM %d f%02d body y %.4f rise %.4f run %.4f dest (%.4f,%.4f,%.4f) face_d %s n %s ang %s" % [
				last, k, g.y, float(p._climb_rise), float(p._climb_run), ld.x, ld.y, ld.z,
				str(snappedf(float(f.get("d", -1.0)), 0.001)) if f.get("hit", false) else "none",
				str((f.n as Vector3).snapped(Vector3(0.01,0.01,0.01))) if f.get("hit", false) else "-",
				str(snappedf(float(f.get("ang", -1.0)), 0.1)) if f.get("hit", false) else "-"])
	Input.action_release("ui_up")
	print("RC WALL end y %.4f (was %.4f) arms %d lifts %d" % [p.global_position.y, y0, int(p._climb_arms), int(p._lifts)])
	w.queue_free()
	for i: int in 4: await physics_frame
	m.exit_interior()
	for i: int in 20: await process_frame
	# ---- 2. H1: the floor normal on every frame of the walk
	if not await _enter(m, "et_house_1_int"):
		print("RC H1 interior never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	var S := _route("et_house_1_int")
	var i5 := -1
	for k in S.size():
		if absf(S[k].y - 0.65) < 0.02: i5 = k; break
	p.teleport(org + S[i5] + Vector3(0, 0.05, 0))
	var aim: Vector3 = S[mini(i5 + 6, S.size() - 1)]
	p.yaw = atan2(-(aim.x - S[i5].x), -(aim.z - S[i5].z))
	for i: int in 25: await physics_frame
	print("RC H1 placed (%.4f,%.4f,%.4f) floor %s" % [iv.to_local(p.global_position).x, iv.to_local(p.global_position).y, iv.to_local(p.global_position).z, str(p.is_on_floor())])
	var tilted := 0
	var worst := 0.0
	Input.action_press("ui_up")
	for k: int in 150:
		await physics_frame
		if not p.is_on_floor(): continue
		var ang: float = rad_to_deg(p.get_floor_normal().angle_to(Vector3.UP))
		if ang > worst: worst = ang
		if ang > 5.0:
			tilted += 1
			var g: Vector3 = iv.to_local(p.global_position)
			print("RC H1 f%03d floor normal %.1f deg off up at (%.4f,%.4f,%.4f)" % [k, ang, g.x, g.y, g.z])
	Input.action_release("ui_up")
	print("RC H1 walk: frames on floor with normal > 5 deg: %d, worst %.1f deg, end y %.4f" % [tilted, worst, iv.to_local(p.global_position).y])
	quit(0)
