extends SceneTree
# Real walking test: from the road centre next to each Main Street shop, hold left/right with physics on and check the door is reached
# (curb step-up, sidewalk, no building collider in the way). Prints WALK lines.
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m); Input.action_press("ui_accept")  # doors open on tap/accept now; held so the walk tests keep entering
	for i in 5: await process_frame
	var fails := 0
	for dr in m.doors:
		var act := "ui_right"
		var start := Vector3(0, 0.1, dr.p[2])
		if dr.kind == "school":
			act = "ui_up"; start = Vector3(dr.p[0], 0.1, -99.0)
		elif dr.p[0] < -12.0:
			start = Vector3(-40.0, 0.1, dr.p[2])  # West Lane centre, walk east
		elif dr.p[0] < 0: act = "ui_left"
		elif dr.p[0] > 0: act = "ui_right"
		if dr.p[0] > 0 and dr.kind != "school": act = "ui_right"
		if dr.p[0] > 9.0 and dr.p[0] < 12.0: act = "ui_right"
		m.player.global_position = start
		m.player.velocity = Vector3.ZERO
		Input.action_press(act)
		var n := 0
		while m.inside_kind == "" and n < 400:
			await physics_frame; n += 1
		for a in ["ui_right", "ui_left", "ui_up"]: Input.action_release(a)
		var ok: bool = m.inside_kind == dr.kind
		if not ok: fails += 1
		print("WALK ", dr.kind, " entered=", ok, " frames=", n, " pos=", m.player.global_position)
		if ok:
			# walk back out: the player faces the room (yaw PI), so "down" heads for the door wall
			var inside: String = m.inside_kind
			Input.action_press("ui_down")
			var k := 0
			while m.inside_kind != "" and k < 300:
				await physics_frame; k += 1
			Input.action_release("ui_down")
			var out: bool = m.inside_kind == ""
			var dbg := str(m.player.global_position - m.interior.global_position if m.interior != null else Vector3.ZERO) + " yaw=" + str(m.player.yaw)
			if not out: fails += 1; m.exit_interior()
			print("WALKOUT ", inside, " exited=", out, " frames=", k, " ", dbg)
			for i in 3: await physics_frame
	quit(1 if fails > 0 else 0)
