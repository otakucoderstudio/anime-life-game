# THREE QUESTIONS, NONE OF THEM A FIX. Read-only.
#  1 THE TAIL OF H5's CLIMB: the last frames of the failing step, with the contact set printed per frame, so
#    "the body is pushed up into the nosing" and "the body simply is not rising" can be told apart.
#  2 THE 1.20 m WALL: does the climb arm there at all, and if a cap of max(0, face_d - radius) were applied,
#    what would it be - 0 (the body rising at a wall, the first attempt's failure) or something else.
#  3 H1: ramp or staircase. A downward survey along H1's own route, at and between samples, printing the
#    surface height and its normal angle - a flat tread reads 0.0 deg, a 35 degree ramp reads 35.0.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_climbtail.gd
extends SceneTree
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
	# ---- 1. the tail of H5's climb, contacts per frame
	if not await _enter(m, "et_house_5_int"):
		print("TAIL H5 interior never built"); quit(1); return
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
	print("TAIL H5 placed (%.4f,%.4f,%.4f) floor %s" % [iv.to_local(p.global_position).x, iv.to_local(p.global_position).y, iv.to_local(p.global_position).z, str(p.is_on_floor())])
	Input.action_press("ui_up")
	var armed_at := -1
	for k: int in 80:
		await physics_frame
		if armed_at < 0 and p._climbing:
			armed_at = k
			print("TAIL ARMED f%02d y0 %.4f rise %.4f run %.4f -> target y %.4f" % [k, float(p._climb_y0), float(p._climb_rise), float(p._climb_run), float(p._climb_y0) + float(p._climb_rise)])
		if armed_at >= 0 and k >= armed_at:
			var g: Vector3 = iv.to_local(p.global_position)
			var rem: float = (float(p._climb_y0) + float(p._climb_rise)) - g.y
			var cs := ""
			for ci in p.get_slide_collision_count():
				var c: KinematicCollision3D = p.get_slide_collision(ci)
				var cp: Vector3 = iv.to_local(c.get_position())
				cs += " [n(%.2f,%.2f,%.2f) at y %.4f z %.4f]" % [c.get_normal().x, c.get_normal().y, c.get_normal().z, cp.y, cp.z]
			print("TAIL f%02d y %.4f dy %+.4f rem %.4f v(%.2f,%.2f) floor %s climb %s%s" % [
				k, g.y, g.y - iv.to_local(p._climb_pre_pos).y if k > armed_at else 0.0, rem,
				p.velocity.x, p.velocity.y, str(p.is_on_floor()), str(p._climbing), cs])
	Input.action_release("ui_up")
	var ge: Vector3 = iv.to_local(p.global_position)
	print("TAIL END (%.4f,%.4f,%.4f) climbing %s" % [ge.x, ge.y, ge.z, str(p._climbing)])
	# ---- 2. the 1.20 m wall, in H5's ground floor where there is room
	var w := _box(m, org + Vector3(-1.2, 0.26 + 0.60, -1.6), Vector3(4.0, 1.20, 0.30))
	for i: int in 4: await physics_frame
	p.teleport(org + Vector3(-1.2, 0.40, 0.2))
	p.yaw = 0.0
	for i: int in 20: await physics_frame
	var a0: int = int(p._climb_arms); var l0: int = int(p._lifts)
	var y0w: float = p.global_position.y
	var nearest := INF
	var nearest_n := Vector3.ZERO
	var nearest_top := NAN
	Input.action_press("ui_up")
	for i: int in 70:
		await physics_frame
		var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
		for hh: float in [0.06, 0.12, 0.18]:
			var from: Vector3 = p.global_position + Vector3(0, hh, 0)
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, -0.34))
			q.exclude = [p.get_rid()]
			var h := space.intersect_ray(q)
			if h.is_empty(): continue
			var dd: float = (h.position.z - p.global_position.z) * -1.0
			if dd < nearest:
				nearest = dd; nearest_n = h.normal
				var top := PhysicsRayQueryParameters3D.create(h.position + Vector3(0, 2.0, -0.05), h.position + Vector3(0, -0.5, -0.05))
				top.exclude = [p.get_rid()]
				var ht := space.intersect_ray(top)
				if not ht.is_empty(): nearest_top = ht.position.y
	Input.action_release("ui_up")
	print("WALL 1.20: arms %d lifts %d y %.4f -> %.4f, nearest face_d %.4f normal %s, face top y %s, cap max(0, face_d - 0.2679) = %.4f" % [
		int(p._climb_arms) - a0, int(p._lifts) - l0, y0w, p.global_position.y, nearest, str(nearest_n.snapped(Vector3(0.01,0.01,0.01))), str(nearest_top), maxf(0.0, nearest - 0.2679)])
	w.queue_free()
	for i: int in 4: await physics_frame
	m.exit_interior()
	for i: int in 20: await process_frame
	# ---- 3. H1: ramp or staircase, by downward survey along the route
	if not await _enter(m, "et_house_1_int"):
		print("TAIL H1 interior never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	var S := _route("et_house_1_int")
	var space2: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var sloped := 0
	var flat := 0
	for k in range(10, mini(30, S.size())):
		var pt: Vector3 = org + S[k] + Vector3(0, 0.30, 0)
		var q := PhysicsRayQueryParameters3D.create(pt, pt + Vector3(0, -3.0, 0))
		q.exclude = [p.get_rid()]
		var h := space2.intersect_ray(q)
		if h.is_empty():
			print("SURVEY %d (%.3f,%.3f,%.3f) nohit" % [k, S[k].x, S[k].y, S[k].z]); continue
		var ang: float = rad_to_deg((h.normal as Vector3).angle_to(Vector3.UP))
		if ang > 2.0: sloped += 1
		else: flat += 1
		print("SURVEY %d route (%.3f,%.3f,%.3f) hit y %.4f (route y %+.4f) normal %.1f deg off up" % [k, S[k].x, S[k].y, S[k].z, h.position.y - org.y, h.position.y - org.y - S[k].y, ang])
	print("SURVEY total flat %d sloped %d" % [flat, sloped])
	quit(0)
