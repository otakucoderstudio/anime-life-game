# THE 1.20 m WALL, IN AN EMPTY SPOT. The earlier control placed the body at a remembered coordinate in H5's ground
# floor and it settled at y 0.6801, 0.42 above the floor, standing on furniture; the five arms it counted were a 0.20
# step at the wall's foot, not the wall. This one finds its standing point from the floor itself: a downward ray that
# hits the floor plane flat, with 1.5 m of clear air in front of it, and builds the wall there.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_wallclean.gd
extends SceneTree
const CAP := 0.22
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
	return {"hit": true, "d": best_d, "n": best.normal}
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	if not await _enter(m, "et_house_5_int"):
		print("WC H5 interior never built"); quit(1); return
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	print("WC interior built, org (%.3f,%.3f,%.3f)" % [org.x, org.y, org.z])
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	# THE STANDING POINT COMES FROM THE FLOOR, NOT FROM A REMEMBERED COORDINATE. A downward ray at the floor plane,
	# flat, and clear of anything for 1.5 m in -z, so the wall can be built in front of it with nothing between.
	var spot := Vector3.INF
	var floor_y := 0.0
	for ix in 12:
		print("WC scan row %d" % ix)
		for iz in 12:
			var c := Vector3(-2.2 + 0.40 * float(ix), 0.0, -2.2 + 0.40 * float(iz))
			var from: Vector3 = org + c + Vector3(0, 1.20, 0)
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -2.4, 0))
			q.exclude = [p.get_rid()]
			var h := space.intersect_ray(q)
			if h.is_empty(): continue
			if rad_to_deg((h.normal as Vector3).angle_to(Vector3.UP)) > 0.5: continue
			if h.position.y - org.y > 0.30: continue
			# clear air in front, at three heights, for 1.5 m
			var clear := true
			for hh: float in [0.10, 0.50, 1.00]:
				var a: Vector3 = h.position + Vector3(0, hh, 0)
				var qa := PhysicsRayQueryParameters3D.create(a, a + Vector3(0, 0, -1.5))
				qa.exclude = [p.get_rid()]
				if not space.intersect_ray(qa).is_empty(): clear = false; break
			if not clear: continue
			spot = h.position; floor_y = h.position.y
			break
		if spot != Vector3.INF: break
	if spot == Vector3.INF:
		print("WC no clear floor spot found"); quit(1); return
	var w := _box(m, spot + Vector3(0, 0.60, -1.20), Vector3(4.0, 1.20, 0.30))
	for i: int in 4: await physics_frame
	p.teleport(spot + Vector3(0, 0.06, 0.0))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	print("WC spot (%.4f,%.4f,%.4f) floor_y %.4f, body settled y %.4f (floor %s), wall top y %.4f, rise above floor %.4f" % [
		iv.to_local(spot).x, iv.to_local(spot).y, iv.to_local(spot).z, floor_y - org.y, p.global_position.y - org.y,
		str(p.is_on_floor()), (spot.y + 1.20) - org.y, (spot.y + 1.20) - floor_y])
	var last: int = int(p._climb_arms)
	var y0: float = p.global_position.y
	var l0: int = int(p._lifts)
	Input.action_press("ui_up")
	for k: int in 70:
		await physics_frame
		if int(p._climb_arms) > last:
			last = int(p._climb_arms)
			var g: Vector3 = iv.to_local(p.global_position)
			var f: Dictionary = _face(p, p._climb_dir)
			var ld: Vector3 = iv.to_local(p._last_dest)
			print("WC ARM %d f%02d body y %.4f rise %.4f run %.4f dest y %.4f face_d %s n %s cap_max0 %s" % [
				last, k, g.y, float(p._climb_rise), float(p._climb_run), ld.y,
				str(snappedf(float(f.get("d", -1.0)), 0.001)) if f.get("hit", false) else "none",
				str((f.n as Vector3).snapped(Vector3(0.01,0.01,0.01))) if f.get("hit", false) else "-",
				str(snappedf(maxf(0.0, float(f.get("d", 0.0)) - 0.2679), 0.001)) if f.get("hit", false) else "-"])
	Input.action_release("ui_up")
	print("WC end body y %.4f (was %.4f, floor %.4f) arms %d lifts %d" % [p.global_position.y - org.y, y0 - org.y, floor_y - org.y, int(p._climb_arms) - 0 + 0, int(p._lifts) - l0])
	quit(0)
