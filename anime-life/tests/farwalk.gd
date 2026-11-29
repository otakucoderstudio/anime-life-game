extends SceneTree
# Real walking (no teleport between legs) from the core out to the far field. Prints reached/stuck per leg.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var p = m.player
	var legs := [["alley east", Vector3(-60, 0, 56)], ["main south far", Vector3(0, 0, 80)]]
	if OS.get_environment("LEGS") == "b": legs = [["west road N", Vector3(-230, 0, 40)], ["village lane", Vector3(-230, 0, 0)]]
	var start := Vector3(-110, 0.1, 56)
	if OS.get_environment("LEGS") == "b": start = Vector3(-230, 0.1, 80)
	if OS.get_environment("LEGS") == "c": legs = [["avenue to corporate", Vector3(170, 0, -100)]]; start = Vector3(120, 0.1, -100)
	p.global_position = start
	for _i in 3: await physics_frame
	for leg in legs:
		var tgt: Vector3 = leg[1]; var frames := 0; var last: Vector3 = p.global_position; var stuck := 0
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
		print("FARWALK ", leg[0], " reached=", (tgt - p.global_position).length() < 1.5, " frames=", frames, " pos=", p.global_position, " y=", snapped(p.global_position.y, 0.01))
	quit()
