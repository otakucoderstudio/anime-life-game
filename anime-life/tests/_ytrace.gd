# THE SEED FRAME. A body suspended 0.155 up a riser is a steady state, and every frame of it is the loop agreeing with
# itself. This traces the body's y from the moment it is placed on the tread, frame by frame, with what the climb was
# reading and doing on each one, so the first frame where y leaves the tread top is visible with the frame before it.
#   AL_ROOM=et_house_5_int xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 \
#       --disable-render-loop -s tests/_ytrace.gd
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
		print("YTRACE %s no sample at y 1.43" % room); quit(1); return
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
	var g0: Vector3 = iv.to_local(p.global_position)
	print("YTRACE %s placed at (%.4f,%.4f,%.4f) on_floor %s normal %s" % [room, g0.x, g0.y, g0.z, str(p.is_on_floor()), str(p.get_floor_normal().snapped(Vector3(0.001,0.001,0.001)))])
	Input.action_press("ui_up")
	for k: int in 30:
		await physics_frame
		var g: Vector3 = iv.to_local(p.global_position)
		var nc: int = p.get_slide_collision_count()
		var n0 := Vector3.ZERO
		if nc > 0:
			var c: KinematicCollision3D = p.get_slide_collision(0)
			n0 = c.get_normal()
		print("YTRACE f%02d (%.4f,%.4f,%.4f) floor %s n0 %s vel %s climb %s rise %.4f destfree %s reason '%s'" % [k, g.x, g.y, g.z, str(p.is_on_floor()), str(n0.snapped(Vector3(0.01,0.01,0.01))), str(p.velocity.snapped(Vector3(0.01,0.01,0.01))), str(p._climbing), float(p._last_rise), str(p._last_dest_free), str(p._dest_reason)])
	Input.action_release("ui_up")
	quit(0)
