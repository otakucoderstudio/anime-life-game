# VELOCITY AGAINST POSITION, FRAME BY FRAME, AT H5'S STALL. The question: a body with nothing in front of it, nothing
# above it and 0.1547 m of air under its feet does not move for 28 frames while its velocity reads 4.21 m/s forward and
# 1.47 up. This prints, every frame: position and the delta, velocity, on_floor, whether the climb is running, and every
# slide contact WITH ITS POSITION, its collider instance id, its shape index, and the triangle the contact point belongs
# to - read by casting a short ray back along the contact normal, because KinematicCollision3D does not carry a triangle.
#   AL_ROOM=et_house_5_int xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 \
#       --disable-render-loop -s tests/_hold.gd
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
		print("HOLD %s no sample at y 1.43" % room); quit(1); return
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for q: int in 60: await process_frame
	m.enter(room, Vector3(0, 0, -40))
	for q: int in 30: await process_frame
	var p = m.player
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	var space: PhysicsDirectSpaceState3D = (m as Node3D).get_world_3d().direct_space_state
	p.teleport(org + S[i] + Vector3(0, 0.05, 0.20))
	var aim: Vector3 = S[mini(i + 6, S.size() - 1)]
	p.yaw = atan2(-(aim.x - S[i].x), -(aim.z - S[i].z))
	for q: int in 25: await physics_frame
	var prev: Vector3 = iv.to_local(p.global_position)
	print("HOLD %s placed (%.4f,%.4f,%.4f)" % [room, prev.x, prev.y, prev.z])
	Input.action_press("ui_up")
	for k: int in 40:
		await physics_frame
		var g: Vector3 = iv.to_local(p.global_position)
		var d: Vector3 = g - prev
		if k >= 6:
			var parts := []
			for ci in p.get_slide_collision_count():
				var c: KinematicCollision3D = p.get_slide_collision(ci)
				var cp: Vector3 = iv.to_local(c.get_position())
				var n: Vector3 = c.get_normal()
				# the triangle behind the contact: a short ray from just off the surface, back along the normal
				var o: Vector3 = c.get_position() + n * 0.02
				var rq := PhysicsRayQueryParameters3D.create(o, o - n * 0.06)
				rq.exclude = [p.get_rid()]
				var rh: Dictionary = space.intersect_ray(rq)
				var tri: String = str(rh.get("face_index")) if not rh.is_empty() else "none"
				var col = c.get_collider()
				parts.append("[pos(%.3f,%.3f,%.3f) n(%.2f,%.2f,%.2f) tri %s id %d sh %d]" % [cp.x, cp.y, cp.z, n.x, n.y, n.z, tri, col.get_instance_id() if col != null else -1, c.get_collider_shape_index()])
			print("HOLD f%02d pos (%.4f,%.4f,%.4f) d (%.5f,%.5f,%.5f) |d| %.5f vel %s floor %s climb %s ticks %d contacts %d %s" % [k, g.x, g.y, g.z, d.x, d.y, d.z, d.length(), str(p.velocity.snapped(Vector3(0.001,0.001,0.001))), str(p.is_on_floor()), str(p._climbing), int(p._climb_ticks), p.get_slide_collision_count(), " ".join(parts)])
		prev = g
	Input.action_release("ui_up")
	quit(0)
