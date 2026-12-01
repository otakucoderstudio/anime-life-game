extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var p = m.player
	var legs := [["over hall lane x19", Vector3(19.0, 0.5, -46.0), -56.5], ["over hall beside stair hole lane x11.0", Vector3(11.0, 0.5, -78.0), -86.0]]
	var fails := 0
	for lg in legs:
		p.teleport(lg[1]); p.yaw = 0.0; for i in 10: await physics_frame
		Input.action_press("ui_up")
		var f := 0; var miny := 9.0; var maxy := -9.0
		while f < 300 and p.global_position.z > float(lg[2]):
			await physics_frame; f += 1
			var y: float = p.global_position.y; miny = minf(miny, y); maxy = maxf(maxy, y)
		Input.action_release("ui_up")
		var ok: bool = p.global_position.z <= float(lg[2]) + 0.2 and miny > -0.1
		print("ROOFWALK ", lg[0], " end z ", snappedf(p.global_position.z, 0.1), " y ", snappedf(miny, 0.01), "..", snappedf(maxy, 0.01), " ", "PASS" if ok else "FAIL"); if not ok: fails += 1
	print("ROOFWALK DONE fails=", fails)
	quit()
