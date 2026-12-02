extends SceneTree
# Walks through the Av5 underpass with the real character: tunnel centre to each stair top and out onto the sidewalk (z 109.0). FAIL if it stalls or does not reach the sidewalk.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var p = m.player; var allok := true
	for dir in [1.0, -1.0]:
		p.teleport(Vector3(0.0, -2.6, 109.0))
		for _i in 10: await physics_frame
		var tgt := Vector3(dir * 22.0, 0.0, 109.0); var frames := 0; var maxy := -9.0; var last: Vector3 = p.global_position; var stall := 0
		while frames < 900:
			var d: Vector3 = tgt - p.global_position; d.y = 0
			if d.length() < 0.5: break
			p.yaw = atan2(-d.x, -d.z); Input.action_press("ui_up")
			await physics_frame; frames += 1; maxy = max(maxy, p.global_position.y)
			if frames % 30 == 0:
				if p.global_position.distance_to(last) < 0.3: stall += 1
				last = p.global_position
		Input.action_release("ui_up")
		var ok: bool = frames < 900 and p.global_position.y > 0.2
		if not ok: allok = false
		print("UGWALK dir ", dir, " frames=", frames, " end=", p.global_position, " maxy=", snappedf(maxy, 0.01), " stalls=", stall, " ", "PASS" if ok else "FAIL")
	print("UGWALK ", "ALL PASS" if allok else "FAIL")
	quit()
