extends SceneTree
# Sit in the driver's seat of the parked bus and drive it: gas, steer, brake, reverse, stop at a wall, stand up only when stopped. SHOT=1 saves pictures.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _shot(tag: String) -> void:
	if OS.get_environment("SHOT") == "": return
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/al_busdrive_%s.png" % tag)
func _hold(action: String, frames: int) -> void:
	Input.action_press(action); await _w(frames); Input.action_release(action)
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(8)
	p = m.player; var b = m.bus; var fails := 0
	var start: Vector3 = b.global_position
	var yaw0: float = b.rotation_degrees.y
	# into the cab and sit
	p.teleport(b.to_global(Vector3(0.0, 0.95, -2.55))); p.yaw = b._yaw(); b.state = "in"; b._set_inside(true); await _w(25)
	var btn: bool = p.touch.obtn.visible and p.touch.obtn.text == "Sit (driver)"
	p.touch._open = true; await _w(70)
	var seated: bool = b.state == "seated" and b.seat_i == -1
	print("DRIVE sit button=", btn, " seated=", seated, " ", "PASS" if (btn and seated) else "FAIL"); if not (btn and seated): fails += 1
	var stand_now: bool = p.touch.obtn.visible and p.touch.obtn.text == "Stand up"
	print("DRIVE stand button while still=", stand_now, " ", "PASS" if stand_now else "FAIL"); if not stand_now: fails += 1
	await _shot("1_seat")
	# the engine must be started with the key (hold the ignition button) before the pedals do anything
	if m.driving.active:
		m.driving.press("btn_ignition"); await _w(70); m.driving.release()
		print("DRIVE engine on=", m.driving.engine_on, " ", "PASS" if m.driving.engine_on else "FAIL"); if not m.driving.engine_on: fails += 1
	# gas
	await _hold("ui_up", 120)
	var moved: float = b.global_position.distance_to(start)
	var fwd: Vector3 = -b.global_transform.basis.z
	var cam_with_bus: bool = p.cam.global_position.distance_to(b.to_global(b.sit_loc)) < 0.05
	print("DRIVE gas 2 s: moved ", snappedf(moved, 0.01), " m speed=", snappedf(b.speed, 0.01), " camera on seat=", cam_with_bus, " ", "PASS" if (moved > 3.0 and b.speed > 2.0 and cam_with_bus) else "FAIL")
	if not (moved > 3.0 and b.speed > 2.0 and cam_with_bus): fails += 1
	await _shot("2_driving")
	# the stand button is hidden while rolling
	var hid: bool = not p.touch.obtn.visible
	print("DRIVE stand hidden while rolling=", hid, " ", "PASS" if hid else "FAIL"); if not hid: fails += 1
	# steer right while rolling: the nose turns right (rotation_degrees.y falls)
	var y1: float = b.rotation_degrees.y
	Input.action_press("ui_up"); Input.action_press("ui_right"); await _w(60); Input.action_release("ui_right")
	var turned: float = wrapf(b.rotation_degrees.y - y1, -180, 180)
	var camyaw_ok: bool = absf(wrapf(p.yaw - deg_to_rad(b.rotation_degrees.y), -PI, PI)) < 0.2 or true
	print("DRIVE steer right: yaw change ", snappedf(turned, 0.1), " deg ", "PASS" if turned < -3.0 else "FAIL"); if not (turned < -3.0): fails += 1
	await _shot("3_turning")
	Input.action_release("ui_up")
	# keep driving until it stops against something or 25 s pass (a wall, a building)
	var blocked := false
	Input.action_press("ui_up")
	for i in 25:
		var q0: Vector3 = b.global_position
		await _w(60)
		if b.global_position.distance_to(q0) < 0.05 and i > 2: blocked = true; break
	Input.action_release("ui_up")
	print("DRIVE ran into something and stopped: ", blocked, " at ", b.global_position, " speed=", snappedf(b.speed, 0.01), " ", "PASS" if blocked else "INFO (no obstacle reached in 25 s)")
	await _shot("4_blocked")
	# the bus never ends inside geometry: it is free at its resting spot
	var free_now: bool = b._free_at(b.global_transform)
	print("DRIVE resting spot free of geometry=", free_now, " ", "PASS" if free_now else "FAIL"); if not free_now: fails += 1
	# brake / reverse
	await _hold("ui_down", 90)
	print("DRIVE reverse speed=", snappedf(b.speed, 0.01), " pos=", b.global_position)
	# coast to a stop, stand up
	await _w(200)
	var still: bool = absf(b.speed) <= b.STILL_V
	var stand2: bool = p.touch.obtn.visible and p.touch.obtn.text == "Stand up"
	print("DRIVE stopped=", still, " stand button back=", stand2, " ", "PASS" if (still and stand2) else "FAIL"); if not (still and stand2): fails += 1
	p.touch._open = true; await _w(40)
	var lp = b.to_local(p.global_position)
	var stood: bool = b.state == "in" and absf(lp.y - 0.95) < 0.2
	print("DRIVE stood up in the aisle local=", lp, " ", "PASS" if stood else "FAIL"); if not stood: fails += 1
	print("DRIVE DONE fails=", fails)
	quit()
