# THE BOB AT THREE STICK SPEEDS. Every climb end is reported - peak above the tread top and frames to settle - at
# half stick, full stick and full stick with SHIFT (the game's run), so a bob that scales with speed is visible.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_bobspeed.gd
extends SceneTree
var _n := 0
var _open := false
var _peak := 0.0
var _target := 0.0
var _t_end := 0
var _settled := -1
var _z0 := 0.0
var _tag := ""
var _endz := 0.0
func _close() -> void:
	if not _open: return
	_open = false
	print("SPD %s step %d ended f%03d target %.4f peak %+.4f over, settled %s frames, end z %.4f" % [
		_tag, _n, _t_end, _target, _peak - _target, (str(_settled) if _settled >= 0 else "never"), _endz])
# EVERY STEP CARRIES ITS OWN TARGET. The earlier version kept one target for the whole walk and overwrote it on
# every climbing frame, so any step closed early by the next climb's end was compared against the next climb.
func _walk(p, iv: Node3D, tag: String, frames: int, strength: float, run: bool) -> void:
	_tag = tag; _n = 0; _open = false
	if run:
		var ev := InputEventKey.new(); ev.keycode = KEY_SHIFT; ev.physical_keycode = KEY_SHIFT; ev.pressed = true
		Input.parse_input_event(ev)
	Input.action_press("ui_up", strength)
	var prev := false
	var tgt := 0.0
	for k: int in frames:
		await physics_frame
		var g: Vector3 = iv.to_local(p.global_position)
		if p._climbing:
			tgt = float(p._climb_y0) + float(p._climb_rise)
			prev = true
			continue
		if prev:
			prev = false
			_close()
			_n += 1
			_open = true
			_target = tgt
			_peak = g.y; _t_end = k; _settled = -1; _z0 = g.z; _endz = g.z
		if _open:
			if g.y > _peak: _peak = g.y
			_endz = g.z
			if _settled < 0 and p.is_on_floor() and absf(g.y - _target) < 0.008:
				_settled = k - _t_end
			if k - _t_end >= 20: _close()
	Input.action_release("ui_up")
	if run:
		var ev2 := InputEventKey.new(); ev2.keycode = KEY_SHIFT; ev2.physical_keycode = KEY_SHIFT; ev2.pressed = false
		Input.parse_input_event(ev2)
	_close()
	print("SPD %s END y %.4f, h %.3f, steps %d" % [tag, iv.to_local(p.global_position).y, p._h.length(), _n])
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
func _place(m, p, room: String) -> void:
	var iv: Node3D = m.interior
	if room == "et_house_5_int":
		var S5 := _route(room)
		var i6 := -1
		for k in S5.size():
			if absf(S5[k].y - 1.43) < 0.01: i6 = k; break
		p.teleport(iv.global_position + S5[i6] + Vector3(0, 0.05, 0.20))
		var aim5: Vector3 = S5[mini(i6 + 6, S5.size() - 1)]
		p.yaw = atan2(-(aim5.x - S5[i6].x), -(aim5.z - S5[i6].z))
	elif room == "et_house_2_int":
		p.teleport(iv.global_position + Vector3(1.40, 1.66, 0.30))
		p.yaw = 0.0
	else:
		var S := _route(room)
		var i5 := -1
		for k in S.size():
			if absf(S[k].y - 0.65) < 0.02: i5 = k; break
		p.teleport(iv.global_position + S[i5] + Vector3(0, 0.05, 0))
		var aim: Vector3 = S[mini(i5 + 6, S.size() - 1)]
		p.yaw = atan2(-(aim.x - S[i5].x), -(aim.z - S[i5].z))
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	for room: String in ["et_house_5_int", "et_house_2_int", "et_house_1_int"]:
		for spec: Array in [[0.5, false, "half"], [1.0, false, "full"], [1.0, true, "run"]]:
			if not await _enter(m, room):
				print("SPD %s never built" % room); continue
			_place(m, p, room)
			for i: int in 25: await physics_frame
			await _walk(p, m.interior, "%s/%s" % [room.replace("et_house_", "H").replace("_int", ""), spec[2]], 150, float(spec[0]), bool(spec[1]))
			m.exit_interior()
			for i: int in 20: await process_frame
	quit(0)
