extends SceneTree
# Walks sidewalks and road edges without ever pressing jump. Fails on any upward velocity without a jump press, more than 12 airborne frames (a curb drop is about 7), or a camera pop over 0.12 m per frame.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var p = m.player
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v7.json"))
	var roads: Array = map["roads"]
	var legs := []
	var picks := ["main_south", "av4", "e_z118", "e_x290", "av5_airport", "av2_ext", "x_70_s"]
	for r in roads:
		if not (r["name"] in picks): continue
		var c: float = r["c"]; var a: float = r["a"]; var b: float = r["b"]
		var mid := (a + b) / 2.0; var h := minf(45.0, (b - a) / 2.0 - 4.0)
		for off in [9.2, -9.2]:
			if r["axis"] == "z": legs.append([r["name"], Vector3(c + off, 0.1, mid - h), Vector3(c + off, 0, mid + h)])
			else: legs.append([r["name"], Vector3(mid - h, 0.1, c + off), Vector3(mid + h, 0, c + off)])
	var only := OS.get_environment("HOP_ONLY")
	if only != "": legs = legs.filter(func(l): return l[0] == only)
	var bad := 0; var total_hops := 0
	for leg in legs:
		var tgt: Vector3 = leg[2]
		p.teleport(leg[1]); for _i in 4: await physics_frame
		var frames := 0; var prev_cam: float = p.cam.global_position.y; var prev_y: float = p.global_position.y
		var air := 0; var maxair := 0; var maxdy := 0.0; var worst := Vector3.ZERO; var hops := 0; var last: Vector3 = p.global_position; var stuck := 0
		while frames < 1500:
			var d: Vector3 = tgt - p.global_position; d.y = 0
			if d.length() < 1.5: break
			p.yaw = atan2(-d.x, -d.z)
			Input.action_press("ui_up")
			await physics_frame; frames += 1
			var up: float = p.cam.global_position.y - prev_cam
			if absf(up) > maxdy: maxdy = absf(up); worst = p.global_position
			if absf(up) > 0.12: print("HOPDBG f=", frames, " pos=", p.global_position, " up=", snapped(up, 0.001), " floor=", p.is_on_floor(), " vy=", snapped(p.velocity.y, 0.01), " off=", snapped(p._step_off, 0.001), " prev_y=", snapped(prev_y, 0.001))
			if p.velocity.y > 1.0: hops += 1
			if not p.is_on_floor(): air += 1; maxair = maxi(maxair, air)
			else: air = 0
			prev_cam = p.cam.global_position.y; prev_y = p.global_position.y
			if frames % 30 == 0:
				if p.global_position.distance_to(last) < 0.5:
					stuck += 1
					if stuck >= 4: break
				else: stuck = 0
				last = p.global_position
		Input.action_release("ui_up")
		var dx: Vector3 = tgt - p.global_position; dx.y = 0
		var ok := hops == 0 and maxair <= 12 and maxdy < 0.12 and dx.length() < 3.0
		if dx.length() >= 3.0: print("HOPWALK FAIL stuck leg ", leg[0], " ends ", dx.length(), " m short")
		if not ok: bad += 1
		total_hops += hops
		print("HOPWALK ", leg[0], " end=", p.global_position, " tgt=", tgt, " frames=", frames, " up_vel_frames=", hops, " max_air_frames=", maxair, " max_cam_dy=", snapped(maxdy, 0.001), " at ", worst, " ", "OK" if ok else "BAD")
	print("HOPWALK legs=", legs.size(), " bad=", bad, " hop_frames=", total_hops)
	quit()
