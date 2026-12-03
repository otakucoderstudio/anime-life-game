extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var ok := true
	var t = m.train
	t.set_process(false); t.dir = -1.0; t.z = t.stop_z_for(-1.0); t._place()
	print("XX anchors: seats=", t.seat_count(), " berths=", t.berth_count())
	ok = ok and t.seat_count() > 0 and t.berth_count() > 0
	# a seat in the lead car
	var seat: Dictionary = t.nearest_seat(t._cars[0].to_global(Vector3(0.0, 1.10, 0.0)), 30.0)
	print("XX nearest seat in lead: ", seat)
	ok = ok and not seat.is_empty() and int(seat.car) == 0
	# a berth in the sleep car
	var berth: Dictionary = t.nearest_berth(t._cars[1].to_global(Vector3(0.0, 1.10, 0.0)), 30.0)
	print("XX nearest berth in sleep: ", berth)
	ok = ok and not berth.is_empty() and int(berth.car) == 1
	# standing away from any seat: nothing in reach
	print("XX check A ", ok)
	var far: Dictionary = t.nearest_seat(t._cars[0].to_global(Vector3(0.0, 1.10, 0.0)) + Vector3(0, 0, 200), 2.2)
	ok = ok and far.is_empty()
	# the Sit button snaps the player onto the anchor
	m.player.teleport(seat.pos + Vector3(0.0, 0.0, 0.6))
	for i in 6: await physics_frame
	for i in 4: await process_frame
	m.player.touch.sitbtn.pressed.emit()
	for i in 4: await process_frame
	print("XX check B ", ok)
	print("XX after Sit: sitting=", m.player.sitting, " at ", m.player.global_position, " seat ", seat.pos)
	ok = ok and m.player.sitting
	ok = ok and Vector2(m.player.global_position.x - seat.pos.x, m.player.global_position.z - seat.pos.z).length() < 0.05
	m.player.touch.sitbtn.pressed.emit()
	for i in 4: await process_frame
	print("XX after second tap: sitting=", m.player.sitting, " pos ", m.player.global_position)
	ok = ok and not m.player.sitting
	print("XX check C ", ok)
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
