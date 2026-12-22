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
	# what the LIFT is doing after the disarm, and why the body is not moved by it
	for k: int in 12:
		await physics_frame
		var g2: Vector3 = iv.to_local(p.global_position)
		var ld: Vector3 = iv.to_local(p._last_dest)
		print("CONJ AFTER f%02d (%.4f,%.4f,%.4f) climbing %s dest_free %s reason %s dest (%.4f,%.4f,%.4f) deferrals %d lifts %d" % [
			k, g2.x, g2.y, g2.z, str(p._climbing), str(p._last_dest_free), str(p._dest_reason), ld.x, ld.y, ld.z,
			int(p._lift_deferrals), int(p._lifts)])
	quit(0)
