extends SceneTree
# Walk east along z = TW_X (x TW_Z0 -> TW_Z1) with the real character; prints y every 4 m.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var p = m.player
	var X: float = float(OS.get_environment("TW_X")) if OS.get_environment("TW_X") != "" else 0.0
	var z0: float = float(OS.get_environment("TW_Z0")) if OS.get_environment("TW_Z0") != "" else 20.0
	var z1: float = float(OS.get_environment("TW_Z1")) if OS.get_environment("TW_Z1") != "" else 160.0
	p.teleport(Vector3(z0, float(OS.get_environment("TW_Y")) if OS.get_environment("TW_Y") != "" else 1.0, X))
	for _i in 10: await physics_frame
	var lastlog := z0; var minY := 99.0; var frames := 0; var worst := 0.0; var prevy: float = p.global_position.y
	while frames < 3000:
		var d: Vector3 = Vector3(z1, 0, X) - p.global_position; d.y = 0
		if d.length() < 1.5: break
		p.yaw = atan2(-d.x, -d.z); Input.action_press("ui_up")
		await physics_frame; frames += 1
		var y: float = p.global_position.y
		worst = min(worst, y - prevy) if absf(y - prevy) > 0 else worst
		prevy = y
		minY = min(minY, y)
		if absf(p.global_position.x - lastlog) >= 4.0:
			lastlog = p.global_position.x
			print("TW x=", snapped(lastlog, 0.1), " y=", snapped(y, 0.01))
		if y < -9.0: print("TW FELL y=", y, " pos=", p.global_position); break
	Input.action_release("ui_up")
	print("TW done x=", X, " frames=", frames, " pos=", p.global_position, " minY=", minY)
	quit()
