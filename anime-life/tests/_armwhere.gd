# WHERE DOES THE CLIMB ARM, AND ON WHAT FACE. Read-only: this changes nothing in the controller and builds no fix.
# It answers two questions asked before a forward cap is built:
#   1 does H1's ramp ever arm the climb, and if so on what face - a riser, or the ramp's own surface
#   2 what would a cap at the face cost H2's working step: run - face_d is the advance the cap would trim
# For every arm it prints the body's place, the floor normal it is standing on (the arm requires < LEVEL_MAX of
# vertical), the face it armed on (distance ahead, normal, triangle) and the climb's own run and rise.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_armwhere.gd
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
# THE FACE, BY THE SAME RAYS THE DERIVATION USES. Nearest hit along the climb direction at the sample heights
# 0.06..cap-0.02, then a second cast back along that face's normal to read the triangle behind it.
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
	var n: Vector3 = best.normal
	var hp: Vector3 = best.position
	var qb := PhysicsRayQueryParameters3D.create(hp - n * 0.30, hp - n * 0.001)
	qb.exclude = [p.get_rid()]
	var hb := space.intersect_ray(qb)
	var tri: int = -1
	if not hb.is_empty() and hb.has("face_index"): tri = int(hb.face_index)
	return {"hit": true, "d": best_d, "n": n, "p": hp, "ang": rad_to_deg(n.angle_to(Vector3.UP)), "tri": tri, "id": int(best.collider_id)}
func _watch(p, iv: Node3D, tag: String, frames: int) -> void:
	var arms0: int = int(p._climb_arms)
	var last: int = arms0
	Input.action_press("ui_up")
	for k: int in frames:
		await physics_frame
		if int(p._climb_arms) > last:
			last = int(p._climb_arms)
			var g: Vector3 = iv.to_local(p.global_position)
			var fn: Vector3 = p.get_floor_normal()
			var dir: Vector3 = p._climb_dir
			var f: Dictionary = _face(p, dir)
			var run: float = float(p._climb_run)
			var rise: float = float(p._climb_rise)
			var line := "%s ARM %d f%02d body (%.4f,%.4f,%.4f) floor %s (%.1f deg off up) run %.4f rise %.4f ratio %.3f" % [
				tag, last, k, g.x, g.y, g.z, str(p.is_on_floor()), rad_to_deg(fn.angle_to(Vector3.UP)), run, rise, run / maxf(rise, 0.0001)]
			if f.get("hit", false):
				line += " | FACE d %.4f n(%.3f,%.3f,%.3f) %.1f deg off up tri %d id %d" % [
					float(f.d), f.n.x, f.n.y, f.n.z, float(f.ang), int(f.tri), int(f.id)]
				line += " | cap would trim %.4f (run - face_d)" % (run - float(f.d))
			else:
				line += " | FACE none within reach"
			var ld: Vector3 = iv.to_local(p._last_dest)
			line += " | DEST (%.4f,%.4f,%.4f)" % [ld.x, ld.y, ld.z]
			print(line)
	Input.action_release("ui_up")
	print("%s END body (%.4f,%.4f,%.4f) arms %d" % [tag, iv.to_local(p.global_position).x, iv.to_local(p.global_position).y, iv.to_local(p.global_position).z, int(p._climb_arms) - arms0])
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	# --- H5 FIRST: the failing step, from the same placement _climbwhy used. Entered first because switching
	# interiors mid-run has left the body embedded before, and a frozen body reads as "no arms".
	if not await _enter(m, "et_house_5_int"):
		print("ARMWHERE H5 interior never built"); quit(1); return
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	var S5 := _route("et_house_5_int")
	var i6 := -1
	for k in S5.size():
		if absf(S5[k].y - 1.43) < 0.01: i6 = k; break
	if i6 < 0:
		print("ARMWHERE H5 no sample at y 1.43"); quit(1); return
	p.teleport(org + S5[i6] + Vector3(0, 0.05, 0.20))
	var aim5: Vector3 = S5[mini(i6 + 6, S5.size() - 1)]
	p.yaw = atan2(-(aim5.x - S5[i6].x), -(aim5.z - S5[i6].z))
	for i: int in 25: await physics_frame
	print("ARMWHERE H5 placed (%.4f,%.4f,%.4f) floor %s normal %.1f deg off up" % [iv.to_local(p.global_position).x, iv.to_local(p.global_position).y, iv.to_local(p.global_position).z, str(p.is_on_floor()), rad_to_deg(p.get_floor_normal().angle_to(Vector3.UP))])
	await _watch(p, iv, "H5", 90)
	m.exit_interior()
	for i: int in 20: await process_frame
	# --- H2's step: the working tread step, from the top tread onto the landing
	if not await _enter(m, "et_house_2_int"):
		print("ARMWHERE H2 interior never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	p.teleport(org + Vector3(1.40, 1.66, 0.30))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	print("ARMWHERE H2 placed (%.4f,%.4f,%.4f) floor %s" % [iv.to_local(p.global_position).x, iv.to_local(p.global_position).y, iv.to_local(p.global_position).z, str(p.is_on_floor())])
	await _watch(p, iv, "H2", 90)
	m.exit_interior()
	for i: int in 20: await process_frame
	# --- H1's stairs: the working stair walk, 150 frames, every arm
	if not await _enter(m, "et_house_1_int"):
		print("ARMWHERE H1 interior never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	var S := _route("et_house_1_int")
	var i5 := -1
	for k in S.size():
		if absf(S[k].y - 0.65) < 0.02: i5 = k; break
	if i5 < 0:
		print("ARMWHERE H1 no sample at y 0.65"); quit(1); return
	p.teleport(org + S[i5] + Vector3(0, 0.05, 0))
	var aim: Vector3 = S[mini(i5 + 6, S.size() - 1)]
	p.yaw = atan2(-(aim.x - S[i5].x), -(aim.z - S[i5].z))
	for i: int in 25: await physics_frame
	print("ARMWHERE H1 placed (%.4f,%.4f,%.4f) floor %s normal %.1f deg off up" % [iv.to_local(p.global_position).x, iv.to_local(p.global_position).y, iv.to_local(p.global_position).z, str(p.is_on_floor()), rad_to_deg(p.get_floor_normal().angle_to(Vector3.UP))])
	await _watch(p, iv, "H1", 150)
	quit(0)
