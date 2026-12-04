extends SceneTree
# walk in through the canopy frontage and try to climb to the upper level
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var p = m.player
	p.teleport(Vector3(146.0, 0.6, -42.0)); p.yaw = 0.0; p.pitch = 0.0
	for i in 10: await physics_frame
	var z_start: float = p.global_position.z
	Input.action_press("ui_up")
	var ymax: float = p.global_position.y
	var trace := []
	for i in 180:
		await physics_frame
		ymax = maxf(ymax, p.global_position.y)
		if i % 30 == 0: trace.append("f%d z%.1f y%.2f" % [i, p.global_position.z, p.global_position.y])
	Input.action_release("ui_up")
	print("MW walkin start z %.1f -> %s ymax %.2f" % [z_start, str(p.global_position), ymax])
	print("MW trace ", " | ".join(trace))
	# inside, look for anything that raises the player: try both directions along x at the atrium
	var raised := 0.0
	for spot in [Vector3(140.0, 0.5, -55.0), Vector3(152.0, 0.5, -55.0), Vector3(146.0, 0.5, -62.0), Vector3(146.0, 0.5, -80.0)]:
		p.teleport(spot)
		for i in 8: await physics_frame
		for dir in [0.0, PI, PI / 2.0, -PI / 2.0]:
			p.yaw = dir
			Input.action_press("ui_up")
			for i in 60:
				await physics_frame
				raised = maxf(raised, p.global_position.y - spot.y)
			Input.action_release("ui_up")
	print("MW highest rise inside %.2f m" % raised)
	quit()
