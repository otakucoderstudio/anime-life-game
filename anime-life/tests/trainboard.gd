extends SceneTree
# Boarding test, from Marwan's phone report: the player walks off the S2 platform through an open doorway into a
# car, walks about inside, is carried while the set runs, and can still get off at an open door.
# It also checks that the car side is solid: a walk at a bay-free stretch of the platform must not put him inside.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var t = m.train
	var p = m.player
	# stand the set at the S2 deck with the doors open; the service brake keeps step() calling _place() without moving
	t.dir = -1.0
	t.z = t.stop_z_for(-1.0)
	t._armed = false
	t.dwell = 0.0
	t._seq = []
	t.phase = "wait"
	t.service_brake = true
	t._place()
	t._set_doors(true)
	for i in 4: await physics_frame
	var ci := 3
	for i in t._cars.size():
		if t.car_doors[i]: ci = i
	var car: Node3D = t._cars[ci]
	var cp: Vector3 = car.global_position
	var door_z: float = cp.z - 2.37                  # the bay between the two leaves at local z -2.37
	var wall_z: float = cp.z + 0.0                   # a stretch of car side between two bays
	print("XX car %d at z %.2f, door z %.2f, wall z %.2f, car floor top %.2f" % [ci, cp.z, door_z, wall_z, cp.y + 1.10])
	# 1. the car side is solid: walking into the body between bays must not board
	p.teleport(Vector3(-3.0, -3.99, wall_z)); p.yaw = 0.0
	for i in 3: await physics_frame
	Input.action_press("ui_right")
	for i in 120: await physics_frame
	Input.action_release("ui_right")
	var wall_x: float = p.global_position.x
	var wall_blocked: bool = wall_x < -1.55 and not t.is_riding()
	print("XX wall walk x %.2f ride=%s blocked=%s" % [wall_x, str(t.is_riding()), str(wall_blocked)])
	# 2. through the open doorway: he must get inside and the ride must latch
	p.teleport(Vector3(-3.0, -3.99, door_z)); p.yaw = 0.0
	for i in 3: await physics_frame
	Input.action_press("ui_right")
	var trace := []
	var got_in := false
	for i in 150:
		await physics_frame
		if i % 15 == 0: trace.append("f%d x%.2f y%.2f ride=%s" % [i, p.global_position.x, p.global_position.y, str(t.is_riding())])
		if p.global_position.x > -0.5:
			got_in = true
			break
	Input.action_release("ui_right")
	print("XX walkin trace ", " | ".join(trace))
	var riding: bool = t.is_riding()
	print("XX walkin got_in=%s x=%.2f y=%.2f ride=%s" % [str(got_in), p.global_position.x, p.global_position.y, str(riding)])
	# 3. he can walk about inside the car instead of being pinned in the doorway
	var x0: float = p.global_position.x
	Input.action_press("ui_right")
	for i in 45: await physics_frame
	Input.action_release("ui_right")
	var dx_inside: float = p.global_position.x - x0
	var z0: float = p.global_position.z
	p.yaw = 0.0            # forward is -z, down the car: the saloon is 2.9 m wide, so a walk across it stops at the far wall
	Input.action_press("ui_up")
	for i in 45: await physics_frame
	Input.action_release("ui_up")
	var dz_inside: float = p.global_position.z - z0
	print("XX inside walk dx %.2f dz %.2f ride=%s pos=%s" % [dx_inside, dz_inside, str(t.is_riding()), str(p.global_position)])
	# 4. carried while the set runs (moved up the line first, so it does not reach the end and turn round)
	t.z = 60.0
	t._place()
	for i in 4: await physics_frame
	var off0: Vector3 = p.global_position - car.global_position
	t.service_brake = false
	var worst := 0.0
	for i in 120:
		await physics_frame
		var off: Vector3 = p.global_position - car.global_position
		worst = maxf(worst, Vector2(off.x - off0.x, off.z - off0.z).length())
	print("XX carry drift worst %.3f m, still riding=%s" % [worst, str(t.is_riding())])
	# 5. and he can get off at an open door
	# 5a. away from the deck the doors stay shut for this car: Get off must refuse (it used to drop him beside the track)
	t._set_doors(true)
	t.get_off()
	var refused: bool = t.is_riding()
	# 5b. back at the deck, with the doors open, he can get off
	t.dir = -1.0; t.service_brake = true; t._seq = []; t.phase = "wait"; t.dwell = 0.0
	t.z = t.stop_z_for(-1.0)
	t._place()
	for i in 4: await physics_frame
	t._set_doors(true)
	for i in 3: await physics_frame
	t.get_off()
	for i in 6: await physics_frame
	var off_ok: bool = refused and (not t.is_riding()) and absf(p.global_position.x - t._x) > 1.5
	print("XX getoff riding=%s x=%.2f ok=%s" % [str(t.is_riding()), p.global_position.x, str(off_ok)])
	# 6. off the train he walks and jumps as before: the ride leaves no gravity or input state behind
	p.teleport(Vector3(-4.6, -3.98, 39.0)); p.yaw = PI / 2.0
	for i in 4: await physics_frame
	var wx: float = p.global_position.x
	Input.action_press("ui_up")
	for i in 24: await physics_frame
	Input.action_release("ui_up")
	var walked: float = wx - p.global_position.x
	for i in 4: await physics_frame
	var y_before: float = p.global_position.y
	p.request_jump()
	var peak: float = y_before
	for i in 12:
		await physics_frame
		peak = maxf(peak, p.global_position.y)
	var jumped: float = peak - y_before
	var free_ok: bool = walked > 0.5 and jumped > 0.3
	print("XX after getoff walked %.2f m, jump rise %.2f m, ok=%s" % [walked, jumped, str(free_ok)])
	var ok: bool = wall_blocked and got_in and riding and absf(dz_inside) > 0.4 and worst < 0.35 and off_ok and free_ok
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit()
