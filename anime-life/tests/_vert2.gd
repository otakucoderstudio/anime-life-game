# WHERE THE VERTICAL VELOCITY COMES FROM. The climb commands a vertical rate of h.length() * rise/hyp. This prints,
# per frame of H5's failing step, that commanded rate beside the velocity the body actually has AFTER move_and_slide,
# so "the climb put it there" and "the solver added it" can be told apart.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_vert.gd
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
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	m.enter("et_house_5_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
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
	var prev_y: float = p.global_position.y
	Input.action_press("ui_up")
	for k: int in 20:
		await physics_frame
		_vert_line(p, iv, k, prev_y)
		prev_y = p.global_position.y
	Input.action_release("ui_up")
	print("VERT H5 end h %.3f" % p._h.length())
	m.exit_interior()
	for i: int in 20: await process_frame
	# H2
	m.enter("et_house_2_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	iv = m.interior
	p.teleport(iv.global_position + Vector3(1.40, 1.66, 0.30))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	prev_y = p.global_position.y
	Input.action_press("ui_up")
	for k: int in 40:
		await physics_frame
		_vert_line(p, iv, k, prev_y)
		prev_y = p.global_position.y
	Input.action_release("ui_up")
	print("VERT H2 end h %.3f" % p._h.length())
	m.exit_interior()
	for i: int in 20: await process_frame
	# H1
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	iv = m.interior
	var S := _route("et_house_1_int")
	var i5 := -1
	for k in S.size():
		if absf(S[k].y - 0.65) < 0.02: i5 = k; break
	p.teleport(iv.global_position + S[i5] + Vector3(0, 0.05, 0))
	var aim: Vector3 = S[mini(i5 + 6, S.size() - 1)]
	p.yaw = atan2(-(aim.x - S[i5].x), -(aim.z - S[i5].z))
	for i: int in 25: await physics_frame
	prev_y = p.global_position.y
	Input.action_press("ui_up")
	for k: int in 40:
		await physics_frame
		_vert_line(p, iv, k, prev_y)
		prev_y = p.global_position.y
	Input.action_release("ui_up")
	print("VERT H1 end h %.3f" % p._h.length())
	quit(0)
func _vert_line(p, iv: Node3D, k: int, prev_y: float) -> void:
	var g: Vector3 = iv.to_local(p.global_position)
	var dy: float = p.global_position.y - prev_y
	var expected := 0.0
	if p._climbing:
		var hyp: float = sqrt(float(p._climb_run) * float(p._climb_run) + float(p._climb_rise) * float(p._climb_rise))
		expected = p._h.length() * (float(p._climb_rise) / hyp)
		var rem: float = (float(p._climb_y0) + float(p._climb_rise)) - p.global_position.y
		if expected * 0.0166667 > rem: expected = maxf(rem / 0.0166667, 0.0)
	print("VERT %s f%02d y %.4f dy %+.4f climb %s cmd v.y %.3f actual %.3f h %.3f" % [
		"R", k, g.y, dy, str(p._climbing), expected, p.velocity.y, p._h.length()])
