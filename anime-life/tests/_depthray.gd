# THE CLIMB'S DEPTH RAY, RE-CAST BY HAND. player/player.gd sets the tread depth from one ray: origin
# global_position + dir * face_d + (0, rise + 0.02, 0), direction dir, length cap * 3.0, excluding the body's own rid.
# When it hits nothing the depth falls back to 2 x radius, which is exactly the 0.5357 H5's climb reported. This walks a
# body up a tread, lets it stall, and then casts that same ray by hand so the answer is "the ray hits this" or "the ray
# is cast from the wrong place", rather than a reading of the fallback.
#   AL_ROOM=et_house_2_int|et_house_5_int xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 \
#       --disable-render-loop -s tests/_depthray.gd
extends SceneTree
func _route(room: String) -> Array:
	var f := FileAccess.open("res://data/east_town_v293/%s.json" % room, FileAccess.READ)
	if f == null: return []
	var d = JSON.parse_string(f.get_as_text())
	var out := []
	for s in d[room]["clear_path"]["route"]["samples"]:
		out.append(Vector3(float(s["x"]), float(s["y"]), float(s["z"])))
	return out
func _initialize() -> void:
	var room: String = OS.get_environment("AL_ROOM")
	if room == "": room = "et_house_5_int"
	var S := _route(room)
	var i := -1
	for k in S.size():
		if absf(S[k].y - 1.43) < 0.01: i = k; break
	if i < 0:
		print("RAY %s no sample at y 1.43" % room); quit(1); return
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for q: int in 60: await process_frame
	m.enter(room, Vector3(0, 0, -40))
	for q: int in 30: await process_frame
	var p = m.player
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	p.teleport(org + S[i] + Vector3(0, 0.05, 0))
	var aim: Vector3 = S[mini(i + 6, S.size() - 1)]
	var d2: Vector3 = aim - S[i]
	p.yaw = atan2(-d2.x, -d2.z)
	for q: int in 25: await physics_frame
	Input.action_press("ui_up")
	for k: int in 40: await physics_frame
	Input.action_release("ui_up")
	var g: Vector3 = iv.to_local(p.global_position)
	print("RAY %s stalled at (%.4f,%.4f,%.4f) reason '%s'" % [room, g.x, g.y, g.z, str(p._dest_reason)])
	var dir := Vector3(-sin(p.yaw), 0, -cos(p.yaw)).normalized()
	var space: PhysicsDirectSpaceState3D = (m as Node3D).get_world_3d().direct_space_state
	# face_d: the face the body is walking into, measured from just above the feet
	var fq := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.02, 0), p.global_position + Vector3(0, 0.02, 0) + dir * 1.2)
	fq.exclude = [p.get_rid()]
	var fh: Dictionary = space.intersect_ray(fq)
	var face_d: float = 0.0
	if not fh.is_empty():
		face_d = Vector2(fh.position.x - p.global_position.x, fh.position.z - p.global_position.z).length()
		var fl: Vector3 = iv.to_local(fh.position)
		print("RAY %s face at room-local (%.4f,%.4f,%.4f) face_d %.4f normal %s" % [room, fl.x, fl.y, fl.z, face_d, str(fh.normal)])
	else:
		print("RAY %s no face within 1.2 m ahead - there is nothing to climb" % room)
	var rise: float = 0.195
	var cap: float = p.step_max
	var o: Vector3 = p.global_position + dir * face_d + Vector3(0, rise + 0.02, 0)
	var dq := PhysicsRayQueryParameters3D.create(o, o + dir * (cap * 3.0))
	dq.exclude = [p.get_rid()]
	var dh: Dictionary = space.intersect_ray(dq)
	var ol: Vector3 = iv.to_local(o)
	if dh.is_empty():
		print("RAY %s depth ray from room-local (%.4f,%.4f,%.4f) dir (%.2f,%.2f,%.2f) length %.3f: NO HIT -> depth falls back to %.4f" % [room, ol.x, ol.y, ol.z, dir.x, dir.y, dir.z, cap * 3.0, p.get("radius") if p.get("radius") != null else 0.2679 * 2.0])
	else:
		var hl: Vector3 = iv.to_local(dh.position)
		print("RAY %s depth ray from room-local (%.4f,%.4f,%.4f) length %.3f: HIT at (%.4f,%.4f,%.4f) dist %.4f normal %s" % [room, ol.x, ol.y, ol.z, cap * 3.0, hl.x, hl.y, hl.z, o.distance_to(dh.position), str(dh.normal)])
	quit(0)
