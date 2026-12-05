extends SceneTree
# Walking out of an open door bay must get the player off the train; a shut door and the wall beside a bay must not.
var m
var t
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _stop() -> void:
	var steps := 0
	while steps < 4000 and not t.doors_open:
		t.step(1.0 / 60.0); steps += 1
		if steps % 20 == 0: await physics_frame
	await _w(4)
func _walk_out(ci: int, local: Vector3) -> Array:
	var car: Node3D = t._cars[ci]
	var bay: Dictionary = t._bays[ci][0]
	var side: float = -1.0 if str(bay.side) == "left" else 1.0
	p.teleport(car.to_global(local))
	await _w(15)
	t._riding = true; t._ride_car = ci
	if p.get("riding") != null: p.riding = true
	p.yaw = (PI / 2.0 if side < 0.0 else -PI / 2.0)
	Input.action_press("ui_up"); await _w(90); Input.action_release("ui_up")
	await _w(20)
	return [t.is_riding(), car.to_local(p.global_position), p.global_position]
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(10)
	t = m.train; p = m.player
	await _stop()
	print("TE doors at the stop: ", str(t.car_doors))
	var ci := 2
	var bay: Dictionary = t._bays[ci][0]
	var mid: float = (float(bay.z0) + float(bay.z1)) * 0.5
	var r := await _walk_out(ci, Vector3(0.0, 1.10, mid))
	var off: bool = not bool(r[0])
	var out_side: bool = absf((r[1] as Vector3).x) > 1.45
	print("TE open bay: riding=%s local=%s world_y=%.2f  %s" % [str(r[0]), str(r[1]), (r[2] as Vector3).y, "PASS" if (off and out_side) else "FAIL"])
	var r2 := await _walk_out(ci, Vector3(0.0, 1.10, 0.0))
	print("TE wall between bays: riding=%s local=%s  %s" % [str(r2[0]), str(r2[1]), "PASS" if bool(r2[0]) and absf((r2[1] as Vector3).x) < 1.2 else "FAIL"])
	var keep: Array = t.car_doors.duplicate()
	for i in t.car_doors.size(): t.car_doors[i] = false
	var r3 := await _walk_out(ci, Vector3(0.0, 1.10, mid))
	print("TE shut doors: riding=%s local=%s  %s" % [str(r3[0]), str(r3[1]), "PASS" if bool(r3[0]) and absf((r3[1] as Vector3).x) < 1.2 else "FAIL"])
	t.car_doors = keep
	quit()
