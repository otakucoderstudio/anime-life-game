# WHY THE CLIMB STALLS, IN ITS OWN NUMBERS. player.gd arms the climb with _climb_y0 = the body's y and _climb_rise =
# the rise it derived, then moves the body along a slope of run/rise. This stands a body on H5's top tread, walks it
# until the climb arms, and prints what the climb armed with, what it moves per frame, and where its own arrival
# condition sits - so the stall is read off the controller rather than inferred from the position trace.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_climbwhy.gd
extends SceneTree
const ROOM := "et_house_5_int"
func _route(room: String) -> Array:
	var f := FileAccess.open("res://data/east_town_v293/%s.json" % room, FileAccess.READ)
	if f == null: return []
	var d = JSON.parse_string(f.get_as_text())
	var out := []
	for s in d[room]["clear_path"]["route"]["samples"]:
		out.append(Vector3(float(s["x"]), float(s["y"]), float(s["z"])))
	return out
func _initialize() -> void:
	var S := _route(ROOM)
	var i := -1
	for k in S.size():
		if absf(S[k].y - 1.43) < 0.01: i = k; break
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for q: int in 60: await process_frame
	m.enter(ROOM, Vector3(0, 0, -40))
	for q: int in 30: await process_frame
	var p = m.player
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	p.teleport(org + S[i] + Vector3(0, 0.05, 0.20))
	var aim: Vector3 = S[mini(i + 6, S.size() - 1)]
	var d2: Vector3 = aim - S[i]
	p.yaw = atan2(-d2.x, -d2.z)
	for q: int in 25: await physics_frame
	var g0: Vector3 = iv.to_local(p.global_position)
	print("WHY placed clear at (%.4f,%.4f,%.4f) floor %s normal %s" % [g0.x, g0.y, g0.z, str(p.is_on_floor()), str(p.get_floor_normal().snapped(Vector3(0.001,0.001,0.001)))])
	Input.action_press("ui_up")
	var armed := false
	for k: int in 60:
		await physics_frame
		if p._climbing and not armed:
			armed = true
			var g: Vector3 = iv.to_local(p.global_position)
			print("WHY ARMED at f%d pos (%.4f,%.4f,%.4f) y0 %.4f rise %.4f run %.4f dir %s ticks %d" % [k, g.x, g.y, g.z, float(p._climb_y0), float(p._climb_rise), float(p._climb_run), str(p._climb_dir), int(p._climb_ticks)])
			print("WHY ARRIVAL would be y0+rise-eps = %.4f (the landing is at 1.8200, so the arrival target is %.4f below it)" % [float(p._climb_y0) + float(p._climb_rise), 1.82 - (float(p._climb_y0) + float(p._climb_rise))])
			print("WHY the climb's own slope: run/rise = %.4f, so per metre of rise it advances %.4f m" % [float(p._climb_run) / float(p._climb_rise), float(p._climb_run) / float(p._climb_rise)])
		if armed and k % 4 == 0:
			var g2: Vector3 = iv.to_local(p.global_position)
			print("WHY f%02d (%.4f,%.4f,%.4f) vel %s ticks %d touch %d" % [k, g2.x, g2.y, g2.z, str(p.velocity.snapped(Vector3(0.01,0.01,0.01))), int(p._climb_ticks), int(p._climb_touch)])
	Input.action_release("ui_up")
	var ge: Vector3 = iv.to_local(p.global_position)
	print("WHY end (%.4f,%.4f,%.4f) climbing %s ticks %d arms %d" % [ge.x, ge.y, ge.z, str(p._climbing), int(p._climb_ticks), int(p._climb_arms)])
	quit(0)
