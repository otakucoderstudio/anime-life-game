extends SceneTree
# Can the player actually walk into the mall? From the avenue through the open canopy frontage, up the 5 cm step onto
# the mall floor, and back out again; and blocked by the front wall either side of it. Input is driven the same way
# the phone does it, so this is the real controller, not a teleport.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var p = m.player
	var fails := 0

	# 1. in through the canopy frontage
	p.teleport(Vector3(146.0, 0.5, -42.0)); p.yaw = 0.0
	for i in 4: await physics_frame
	Input.action_press("ui_up")
	var trace := []
	for i in 200:
		await physics_frame
		if i % 40 == 0: trace.append("f%d z%.2f y%.2f" % [i, p.global_position.z, p.global_position.y])
	Input.action_release("ui_up")
	var in_z: float = p.global_position.z
	var in_y: float = p.global_position.y
	var inside: bool = in_z < -50.0 and absf(in_y - 0.40) < 0.12
	if not inside: fails += 1
	root.get_viewport().get_texture().get_image().save_png("/downloads/mall_walkin.png")
	print("XX walk in: z %.2f y %.2f  %s  (%s)" % [in_z, in_y, "ok" if inside else "FAIL", " ".join(trace)])

	# 2. back out the same way, down the step onto the walkway
	Input.action_press("ui_down")
	for i in 220: await physics_frame
	Input.action_release("ui_down")
	var out_z: float = p.global_position.z
	var out_y: float = p.global_position.y
	var outside: bool = out_z > -46.0 and out_y < 0.45
	if not outside: fails += 1
	print("XX walk out: z %.2f y %.2f  %s" % [out_z, out_y, "ok" if outside else "FAIL"])

	# 3. the front wall either side of the canopy is solid
	for x in [125.0, 168.0]:
		p.teleport(Vector3(x, 0.5, -42.0)); p.yaw = 0.0
		for i in 4: await physics_frame
		Input.action_press("ui_up")
		for i in 150: await physics_frame
		Input.action_release("ui_up")
		var z: float = p.global_position.z
		var blocked: bool = z > -49.1
		if not blocked: fails += 1
		print("XX wall at x %.0f: walked to z %.2f  %s" % [x, z, "ok" if blocked else "FAIL"])

	# 4. and the side of the building is solid from the east street
	p.teleport(Vector3(182.0, 0.5, -69.5)); p.yaw = 0.0
	for i in 4: await physics_frame
	Input.action_press("ui_left")
	for i in 150: await physics_frame
	Input.action_release("ui_left")
	var ex: float = p.global_position.x
	var side_ok: bool = ex > 173.5
	if not side_ok: fails += 1
	print("XX east side: walked to x %.2f  %s" % [ex, "ok" if side_ok else "FAIL"])

	print("XX mallenter %s" % ("PASS" if fails == 0 else "FAIL %d" % fails))
	quit()
