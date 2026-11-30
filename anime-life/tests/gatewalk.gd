extends SceneTree
# Real walking through the perimeter gates and along airport lots. expect=true: must reach; expect=false: must be blocked by a wall.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var p = m.player
	var legs := [
		["mil gate in", Vector3(-173, 0.1, 100), Vector3(-173, 0, 116), true],
		["mil gate out", Vector3(-173, 0.1, 116), Vector3(-173, 0, 100), true],
		["mil wall blocked", Vector3(-150, 0.1, 100), Vector3(-150, 0, 130), false],
		["pri gate in", Vector3(-50, 0.1, 170), Vector3(-50, 0, 186), true],
		["pri gate out", Vector3(-50, 0.1, 186), Vector3(-50, 0, 170), true],
		["pri wall blocked", Vector3(-30, 0.1, 170), Vector3(-30, 0, 195), false],
		["airport road side", Vector3(250, 0.1, 104), Vector3(390, 0, 104), true],
		["air hangar1 front", Vector3(231, 0.1, 100), Vector3(231, 0, 113), true],
		["air hangar2 front", Vector3(412, 0.1, 100), Vector3(412, 0, 113), true],
		["air hangar1 blocked", Vector3(231, 0.1, 117), Vector3(231, 0, 150), false],
		["air terminal blocked", Vector3(320, 0.1, 100), Vector3(320, 0, 140), false]]
	var okc := 0
	for leg in legs:
		p.teleport(leg[1])
		for _i in 4: await physics_frame
		var tgt: Vector3 = leg[2]; var frames := 0; var last: Vector3 = p.global_position; var stuck := 0
		while frames < 2400:
			var d: Vector3 = tgt - p.global_position; d.y = 0
			if d.length() < 1.5: break
			p.yaw = atan2(-d.x, -d.z)
			Input.action_press("ui_up")
			await physics_frame; frames += 1
			if frames % 60 == 0:
				if p.global_position.distance_to(last) < 1.0: stuck += 1
				else: stuck = 0
				last = p.global_position
				if stuck >= 2: break
		Input.action_release("ui_up")
		var dd: Vector3 = tgt - p.global_position; dd.y = 0
		var reached: bool = dd.length() < 2.0
		var good: bool = reached == leg[3]
		if good: okc += 1
		print("GATEWALK ", leg[0], " reached=", reached, " expect=", leg[3], " ", "PASS" if good else "FAIL", " frames=", frames, " pos=", p.global_position)
	print("GATEWALK total ", okc, "/", legs.size())
	quit()
