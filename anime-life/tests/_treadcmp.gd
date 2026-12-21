# TWO BODIES DOING THE SAME THING IN TWO HOUSES. Put each on a tread at y 1.430, walk it up the flight, and read the
# contact at the frame it actually climbs: how many contacts, their normals, the collider's instance id, the velocity and
# the travel of that frame. H1 climbs its flush stairs and H5 stops on its, so the difference is in here somewhere.
#   AL_ROOM=et_house_1_int|et_house_5_int xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 \
#       --disable-render-loop -s tests/_treadcmp.gd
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
	if room == "": room = "et_house_1_int"
	var S := _route(room)
	if S.is_empty():
		print("TREAD %s no route" % room); quit(1); return
	var i := -1
	for k in S.size():
		if absf(S[k].y - 1.43) < 0.01: i = k; break
	if i < 0:
		print("TREAD %s no sample at y 1.43" % room); quit(1); return
	var start: Vector3 = S[i]
	var aim: Vector3 = S[mini(i + 6, S.size() - 1)]
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for q: int in 60: await process_frame
	m.enter(room, Vector3(0, 0, -40))
	for q: int in 30: await process_frame
	if m.interior == null:
		print("TREAD %s interior never built" % room); quit(1); return
	var p = m.player
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	p.teleport(org + start + Vector3(0, 0.05, 0))
	var d2: Vector3 = aim - start
	p.yaw = atan2(-d2.x, -d2.z)
	for q: int in 25: await physics_frame
	var g0: Vector3 = iv.to_local(p.global_position)
	print("TREAD %s start room-local (%.4f,%.4f,%.4f) aim (%.4f,%.4f,%.4f)" % [room, g0.x, g0.y, g0.z, aim.x, aim.y, aim.z])
	var prev: Vector3 = g0
	var captured := false
	Input.action_press("ui_up")
	for k: int in 120:
		await physics_frame
		var g: Vector3 = iv.to_local(p.global_position)
		var travel: float = Vector2(g.x - prev.x, g.z - prev.z).length()
		if not captured and g.y > g0.y + 0.03:
			captured = true
			var nc: int = p.get_slide_collision_count()
			var parts := []
			for ci in nc:
				var c: KinematicCollision3D = p.get_slide_collision(ci)
				var col = c.get_collider()
				parts.append("n%s id%d" % [str(c.get_normal().snapped(Vector3(0.01, 0.01, 0.01))), col.get_instance_id() if col != null else -1])
			print("TREAD %s CLIMBED at frame %d to y %.4f, travel this frame %.4f, contacts %d %s, velocity %s, floor normal %s" % [room, k, g.y, travel, nc, str(parts), str(p.velocity), str(p.get_floor_normal().snapped(Vector3(0.01, 0.01, 0.01)))])
		prev = g
		if k % 20 == 0:
			print("TREAD %s f%3d (%.4f,%.4f,%.4f) travel %.4f floor %s" % [room, k, g.x, g.y, g.z, travel, str(p.is_on_floor())])
	Input.action_release("ui_up")
	var ge: Vector3 = iv.to_local(p.global_position)
	print("TREAD %s end (%.4f,%.4f,%.4f) climbed %s, lifts %d, reason '%s'" % [room, ge.x, ge.y, ge.z, str(captured), int(p._lifts), str(p._dest_reason)])
	quit(0)
