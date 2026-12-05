extends SceneTree
# S1 boarding, the station Marwan actually hit: the north set stands at the S1 deck, doors open, and the player
# walks off the platform through a doorway into a car. Checks the walk-in, walking about inside, being carried and
# getting off again. The S1 deck edge is at x 16.3 and the car centre at x 18, so the walk crosses a gap the S2
# test never sees.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var t = m.train_north
	var p = m.player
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
	print("XX S1 lead z %.2f x %.2f deck %s doors %s" % [t.z, t._x, str(t.deck), str(t.car_doors)])
	var ci := -1
	for i in t._cars.size():
		if t.car_doors[i]: ci = i
	if ci < 0: print("XX RESULT FAIL no car at the deck"); quit(); return
	var car: Node3D = t._cars[ci]
	var cp: Vector3 = car.global_position
	# the middle doorway of that car, in world space: walking at the car centre only hits the solid side panel
	var bays: Array = t._bays[ci]
	var bay: Dictionary = bays[bays.size() / 2]
	var door_z: float = car.to_global(Vector3(0.0, 1.10, (float(bay.z0) + float(bay.z1)) / 2.0)).z
	print("XX car %d centre %s floor top %.2f, doorway z %.2f" % [ci, str(cp), cp.y + 1.10, door_z])
	# 1. the car side is solid: walking at the car centre must not put him inside
	p.teleport(Vector3(15.6, cp.y + 0.9, cp.z))
	p.yaw = -PI / 2.0
	for i in 4: await physics_frame
	Input.action_press("ui_up")
	for i in 90: await physics_frame
	Input.action_release("ui_up")
	var wall_x: float = p.global_position.x
	var wall_blocked: bool = wall_x < 16.7 and not t.is_riding()
	print("XX wall walk x %.2f ride=%s blocked=%s" % [wall_x, str(t.is_riding()), str(wall_blocked)])
	# 2. stand on the deck in front of that doorway and walk east into it
	var deck_x := 15.6
	p.teleport(Vector3(deck_x, cp.y + 0.9, door_z))
	p.yaw = -PI / 2.0      # facing +x
	for i in 6: await physics_frame
	print("XX stand %s" % str(p.global_position))
	Input.action_press("ui_up")
	var trace := []
	var got_in := false
	for i in 150:
		await physics_frame
		if i % 10 == 0: trace.append("f%d x%.2f y%.2f ride=%s" % [i, p.global_position.x, p.global_position.y, str(t.is_riding())])
		if t.is_riding():
			got_in = true
			break
	Input.action_release("ui_up")
	print("XX walkin trace ", " | ".join(trace))
	print("XX walkin got_in=%s pos=%s ride=%s" % [str(got_in), str(p.global_position), str(t.is_riding())])
	# inside: he can move about the saloon
	var z0: float = p.global_position.z
	p.yaw = 0.0            # forward is -z, along the saloon
	Input.action_press("ui_up")
	for i in 40: await physics_frame
	Input.action_release("ui_up")
	var dz: float = p.global_position.z - z0
	print("XX inside walk dz %.2f ride=%s pos=%s" % [dz, str(t.is_riding()), str(p.global_position)])
	# carried while the set runs north (moved up the line first so it does not reach the tunnel end)
	t.z = -60.0
	t._place()
	for i in 4: await physics_frame
	var off0: Vector3 = p.global_position - car.global_position
	t.service_brake = false
	var worst := 0.0
	for i in 120:
		await physics_frame
		var off: Vector3 = p.global_position - car.global_position
		worst = maxf(worst, Vector2(off.x - off0.x, off.z - off0.z).length())
	print("XX carry drift worst %.3f m ride=%s" % [worst, str(t.is_riding())])
	# and off again through a doorway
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
	for i in 8: await physics_frame
	var off_ok: bool = refused and (not t.is_riding()) and absf(p.global_position.x - t._x) > 1.5
	print("XX getoff ride=%s x=%.2f ok=%s" % [str(t.is_riding()), p.global_position.x, str(off_ok)])
	var ok: bool = wall_blocked and got_in and absf(dz) > 0.3 and worst < 0.35 and off_ok
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit()
