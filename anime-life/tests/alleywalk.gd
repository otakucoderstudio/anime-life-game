extends SceneTree
# Hotaru alley pieces: real walking along an alley through a crossing and over mid-run seams, and a sideways step over the kerb.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var p = m.player; var fails := 0
	# [name, start, yaw (rad; 0 faces -Z, PI/2 faces -X, -PI/2 faces +X, PI faces +Z), axis, target]
	var legs := [["alley z56 east through crossings x-97.5 and x-35", Vector3(-110.0, 0.1, 56.0), -PI / 2.0, "x", -25.0],
		["alley x-35 south through crossings", Vector3(-35.0, 0.1, 48.0), PI, "z", 100.0],
		["alley x35 north", Vector3(35.0, 0.1, 150.0), 0.0, "z", 100.0]]
	for lg in legs:
		p.teleport(lg[1]); p.yaw = lg[2]; for i in 15: await physics_frame
		Input.action_press("ui_up")
		var f := 0; var miny := 9.0; var maxy := -9.0
		var done := false
		while f < 1400 and not done:
			await physics_frame; f += 1
			var y: float = p.global_position.y; miny = minf(miny, y); maxy = maxf(maxy, y)
			var a: float = p.global_position.x if lg[3] == "x" else p.global_position.z
			done = (a >= lg[4]) if (lg[2] == -PI / 2.0 or lg[2] == PI) else (a <= lg[4])
		Input.action_release("ui_up")
		var ok: bool = done and miny > -0.3 and maxy < 0.5
		print("ALLEYWALK ", lg[0], " frames ", f, " end ", p.global_position, " y ", snappedf(miny, 0.01), "..", snappedf(maxy, 0.01), " ", "PASS" if ok else "FAIL"); if not ok: fails += 1
	# sideways over the kerb: from the slab at z 56 toward +z across the kerb (kerb 0.18 high) at x -60 (mid-run)
	p.teleport(Vector3(-60.0, 0.1, 56.0)); p.yaw = PI; for i in 15: await physics_frame
	Input.action_press("ui_up")
	var f2 := 0; var maxy2 := -9.0
	while f2 < 160: await physics_frame; f2 += 1; maxy2 = maxf(maxy2, p.global_position.y)
	Input.action_release("ui_up")
	var ok2: bool = p.global_position.z > 58.0 and maxy2 < 0.5
	print("ALLEYWALK kerb step z ", snappedf(p.global_position.z, 0.01), " maxy ", snappedf(maxy2, 0.01), " ", "PASS" if ok2 else "FAIL"); if not ok2: fails += 1
	print("ALLEYWALK DONE fails=", fails)
	quit()
