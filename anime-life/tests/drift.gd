extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m); Input.action_press("ui_accept")  # doors open on tap/accept now; held so the walk tests keep entering
	for i in 5: await process_frame
	for kind in ["library", "cafe", "library", "home"]:
		m.enter(kind, Vector3(0, 0.1, 0))
		var p = m.player
		print("DRIFT ", kind, " spawn=", p.global_position, " interior=", m.interior.global_position)
		var ex := OS.get_environment("EXP")
		if ex == "snap": p.floor_snap_length = 0.0
		if ex == "stop": p.floor_stop_on_slope = false
		
		for i in 6:
			if i == 0 and OS.get_environment("WAITF") != "": await process_frame
			await physics_frame
			print("  f", i, p.global_position - m.interior.global_position, " vel=", p.velocity, " floor=", p.is_on_floor())
		m.exit_interior()
		for i in 5: await physics_frame
	quit()
