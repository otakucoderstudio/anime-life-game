extends SceneTree
# Real walk from the beach onto the pier and out to its far end, then back. Prints deck height.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var p = m.player
	var legs := [["hill r40 climb", Vector3(-292, 0.1, 100), Vector3(-292, 0, 142), true],
		["hill r40 down", Vector3(-292, 11.0, 142), Vector3(-292, 0, 100), true],
		["onsen lot to bathhouse blocked", Vector3(-273.5, 0.1, 216), Vector3(-273.5, 0, 190), false],
		["around onsen", Vector3(-250, 0.1, 185), Vector3(-250, 0, 225), true]]
	var okc := 0
	var fell := false
	for leg in legs:
		p.teleport(leg[1])
		for _i in 4: await physics_frame
		var tgt: Vector3 = leg[2]; var frames := 0; var last: Vector3 = p.global_position; var stuck := 0; var ymax := -9.0
		var side := 0; var side_left := 0; var lane := 0.0; var sd := 1.0
		while frames < 3000:
			var d: Vector3 = tgt - p.global_position; d.y = 0
			if d.length() < 1.5: break
			var aim: Vector3 = d
			if side_left > 0: aim = Vector3(sd * 3.0, 0, d.z * 0.3); side_left -= 1
			p.yaw = atan2(-aim.x, -aim.z)
			Input.action_press("ui_up")
			await physics_frame; frames += 1
			ymax = maxf(ymax, p.global_position.y)
			if p.global_position.y < -1.0 and not fell: fell = true; print("HILLWALK FELL at ", p.global_position, " leg=", leg[0], " side_left=", side_left)
			if frames % 30 == 0:
				if p.global_position.distance_to(last) < 0.6:
					stuck += 1; side_left = 40; sd = -sd
					if stuck >= 12: break
				else: stuck = 0
				last = p.global_position
		Input.action_release("ui_up")
		var dd: Vector3 = tgt - p.global_position; dd.y = 0
		var reached: bool = dd.length() < 2.0
		if reached == leg[3]: okc += 1
		print("HILLWALK ymax ", snapped(ymax, 0.1))
		print("HILLWALK ", leg[0], " reached=", reached, " frames=", frames, " pos=", p.global_position, " max_y=", snapped(ymax, 0.01))
	print("HILLWALK total ", okc, "/", legs.size())
	quit()
