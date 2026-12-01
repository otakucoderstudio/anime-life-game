extends SceneTree
# S1 climb v2: real walking from the track bed up the ramp onto the platform deck and back down, both ways. SHOT=1 saves renders.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _shot(tag: String) -> void:
	if OS.get_environment("SHOT") == "": return
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/al_climb_%s.png" % tag)
func _hold(action: String, frames: int) -> void:
	Input.action_press(action)
	await _w(frames)
	Input.action_release(action)
func _until(action: String, cond: Callable, maxf: int) -> void:
	Input.action_press(action)
	var n := 0
	while n < maxf and not cond.call():
		await physics_frame; n += 1
	Input.action_release(action)
	await _w(8)
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(8)
	p = m.player; var fails := 0
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_b2.json")).climb
	var ox: float = c.origin[0]; var oz: float = c.origin[2]
	# 1. up: start on the track bed at the foot of the ramp, walk toward -Z
	p.teleport(Vector3(ox, -5.5, oz + 3.2)); p.yaw = 0.0; await _w(20)
	await _shot("1_foot")
	var y_start: float = p.global_position.y
	await _hold("ui_up", 45)
	var mid_y: float = p.global_position.y
	await _shot("2_mid")
	await _until("ui_up", func(): return p.global_position.z < oz - 1.35, 200)
	var top: Vector3 = p.global_position
	var up_ok: bool = y_start < -5.3 and mid_y > y_start + 0.3 and top.y > -4.1 and top.z < oz - 1.0 and absf(top.x - ox) < 0.4
	print("CLIMB up: y ", snappedf(y_start, 0.01), " -> mid ", snappedf(mid_y, 0.01), " -> top ", top, " ", "PASS" if up_ok else "FAIL"); if not up_ok: fails += 1
	await _shot("3_landing")
	# 2. landing to the platform deck (step off to -X), then back to the landing
	p.yaw = PI / 2.0; await _until("ui_up", func(): return p.global_position.x < 15.6, 120)
	var deck: Vector3 = p.global_position
	var deck_ok: bool = deck.x < 16.1 and absf(deck.y + 4.0) < 0.12
	print("CLIMB landing -> deck at ", deck, " ", "PASS" if deck_ok else "FAIL"); if not deck_ok: fails += 1
	await _shot("4_deck")
	p.yaw = -PI / 2.0; await _until("ui_up", func(): return p.global_position.x > ox - 0.1, 120)
	var back: Vector3 = p.global_position
	var back_ok: bool = back.x > ox - 0.4 and back.x < ox + 0.45 and absf(back.y + 4.0) < 0.12
	print("CLIMB deck -> landing at ", back, " ", "PASS" if back_ok else "FAIL"); if not back_ok: fails += 1
	# 3. down: turn to +Z and walk down the ramp to the track bed
	p.yaw = PI; await _until("ui_up", func(): return p.global_position.z > oz + 2.5, 300)
	var foot: Vector3 = p.global_position
	var down_ok: bool = foot.y < -5.35 and foot.z > oz + 1.5 and absf(foot.x - ox) < 0.5
	print("CLIMB down: now ", foot, " ", "PASS" if down_ok else "FAIL"); if not down_ok: fails += 1
	# 4. the climb does not block the track corridor (x 17.3 and beyond) nor the stair at z -74.3..-70.5
	p.teleport(Vector3(17.9, -5.5, oz + 6.0)); p.yaw = 0.0; await _w(10)
	await _until("ui_up", func(): return p.global_position.z < oz - 4.0, 400)
	var tr: Vector3 = p.global_position
	var track_ok: bool = tr.z < oz - 4.0 and absf(tr.y + 5.55) < 0.2
	print("CLIMB walk along the track past the piece: ", tr, " ", "PASS" if track_ok else "FAIL"); if not track_ok: fails += 1
	# 5. a walk along the platform edge past the piece stays on the deck (no collider on the deck side)
	p.teleport(Vector3(15.6, -3.95, oz + 6.0)); p.yaw = 0.0; await _w(10)
	await _until("ui_up", func(): return p.global_position.z < oz - 4.0, 400)
	var pl: Vector3 = p.global_position
	var pl_ok: bool = pl.z < oz - 4.0 and absf(pl.y + 4.0) < 0.12
	print("CLIMB walk along the platform past the piece: ", pl, " ", "PASS" if pl_ok else "FAIL"); if not pl_ok: fails += 1
	# 6. end guard: walking on along -Z from the landing must stop at the railing, not drop to the track bed
	p.teleport(Vector3(ox, -3.95, oz - 1.1)); p.yaw = 0.0; await _w(8)
	await _hold("ui_up", 120)
	var gd: Vector3 = p.global_position
	var g_ok: bool = absf(gd.y + 4.0) < 0.12 and gd.z > oz - 1.66 and gd.z < oz - 1.2
	print("CLIMB end guard stops the walk at ", gd, " ", "PASS" if g_ok else "FAIL"); if not g_ok: fails += 1
	await _shot("6_guard")
	print("CLIMB DONE fails=", fails)
	quit()
