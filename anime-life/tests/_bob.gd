# THE BOB, MEASURED AS A PLAYER WOULD FEEL IT. On every climb end this tracks the body for 20 frames: how far above
# the tread top it goes, how many frames until it is standing on the floor within 5 mm of that top, and where it ends
# up in z against the tread's footprint. Run against a player.gd whose final-frame scaling is disabled.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_bob.gd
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
# walk, and for every climb end report the bob. `tag` names the room in every line.
func _walk(p, iv: Node3D, tag: String, frames: int) -> void:
	var prev := false
	var target := 0.0
	var pending := 0
	var peak := 0.0
	var t_end := 0
	var settled := -1
	var z0 := 0.0
	var n_end := 0
	Input.action_press("ui_up")
	for k: int in frames:
		await physics_frame
		var g: Vector3 = iv.to_local(p.global_position)
		if p._climbing:
			target = float(p._climb_y0) + float(p._climb_rise)
			prev = true
			continue
		if prev:
			# a climb ended on this frame: close the previous track and open a new one
			prev = false
			n_end += 1
			pending = 20
			peak = g.y
			t_end = k
			settled = -1
			z0 = g.z
		if pending > 0:
			pending -= 1
			if g.y > peak: peak = g.y
			if settled < 0 and p.is_on_floor() and absf(g.y - target) < 0.008:
				settled = k - t_end
			if pending == 0:
				print("%s step %d ended f%03d target %.4f: peak %+.4f over, settled %s frames, end (%.4f,%.4f,%.4f) floor %s, z moved %+.4f" % [
					tag, n_end, t_end, target, peak - target, (str(settled) if settled >= 0 else "never"), g.x, g.y, g.z, str(p.is_on_floor()), g.z - z0])
	Input.action_release("ui_up")
	print("%s END y %.4f, steps seen %d" % [tag, iv.to_local(p.global_position).y, n_end])
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	if not await _enter(m, "et_house_5_int"):
		print("BOB H5 never built"); quit(1); return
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
	await _walk(p, iv, "BOB H5", 80)
	m.exit_interior()
	for i: int in 20: await process_frame
	if not await _enter(m, "et_house_2_int"):
		print("BOB H2 never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	p.teleport(org + Vector3(1.40, 1.66, 0.30))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	await _walk(p, iv, "BOB H2", 90)
	m.exit_interior()
	for i: int in 20: await process_frame
	if not await _enter(m, "et_house_1_int"):
		print("BOB H1 never built"); quit(1); return
	iv = m.interior; org = iv.global_position
	var S := _route("et_house_1_int")
	var i5 := -1
	for k in S.size():
		if absf(S[k].y - 0.65) < 0.02: i5 = k; break
	p.teleport(org + S[i5] + Vector3(0, 0.05, 0))
	var aim: Vector3 = S[mini(i5 + 6, S.size() - 1)]
	p.yaw = atan2(-(aim.x - S[i5].x), -(aim.z - S[i5].z))
	for i: int in 25: await physics_frame
	await _walk(p, iv, "BOB H1", 150)
	quit(0)
