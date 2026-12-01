extends SceneTree
# L10 home exterior: walk (real input) from the street to its door, check the street stays walkable, then tap-to-enter and tap-to-exit.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var p = m.player; var fails := 0
	var dr: Dictionary = {}
	for d in m.doors:
		if String(d.kind) == "home": dr = d
	if dr.is_empty(): print("L10DOOR no home door FAIL"); quit(); return
	var dp := Vector3(dr.p[0], 0.1, dr.p[2]); var side: int = int(dr.side)
	print("L10DOOR door at ", dp, " side ", side)
	p.teleport(dp + Vector3(6.0 * side, 0.1, 0.0)); p.yaw = PI / 2.0 if side > 0 else -PI / 2.0
	for i in 20: await physics_frame
	Input.action_press("ui_up")
	var f := 0; var miny := 9.0; var maxy := -9.0
	while f < 400 and absf(p.global_position.x - dp.x) > 0.8:
		await physics_frame; f += 1
		miny = minf(miny, p.global_position.y); maxy = maxf(maxy, p.global_position.y)
	Input.action_release("ui_up")
	for i in 20: await physics_frame
	var near: bool = absf(p.global_position.x - dp.x) <= 1.0
	var shown: bool = p.touch.obtn.visible
	var outside: bool = m.inside_kind == ""
	p.touch._open = true
	for i in 40: await physics_frame
	var entered: bool = m.inside_kind == "home"
	if entered:
		var sp: Dictionary = m.interior_specs["home"]
		p.teleport(m.interior.global_position + Vector3(float(sp.door_x), 0.1, -float(sp.hz) + 0.3))
		for i in 40: await physics_frame
		p.touch._open = true
		for i in 40: await physics_frame
	var exited: bool = m.inside_kind == ""
	var ok: bool = near and shown and outside and entered and exited and miny > -0.2
	print("L10DOOR walked_to_door=", near, " button=", shown, " outside_before_tap=", outside, " entered=", entered, " exited=", exited, " y ", snappedf(miny, 0.01), "..", snappedf(maxy, 0.01), " ", "PASS" if ok else "FAIL")
	if not ok: fails += 1
	print("L10DOOR DONE fails=", fails)
	quit()
