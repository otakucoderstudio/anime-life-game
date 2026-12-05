extends SceneTree
# A rider must be able to walk from one carriage into the next through the gangway while the set is running, on the
# straight and on the curve, and must never drop below the car floor on the way.
var m
var t
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
# face the riding car's own forward, so the walk follows the car and not a fixed world heading (the set turns on the curve)
func _face(extra: float) -> void:
	var c: Node3D = t._cars[t._ride_car]
	var v: Vector3 = c.global_transform.basis.z
	p.yaw = atan2(v.x, v.z) + extra
func _board(car_i: int) -> float:
	var car: Node3D = t._cars[car_i]
	var lp := Vector3(0.0, 1.10, 4.0)
	p.teleport(car.to_global(lp))
	await _w(20)
	t._riding = true; t._ride_car = car_i
	t._ride_local = lp
	t._ride_world = car.to_global(lp)
	if p.get("riding") != null: p.riding = true
	var extra := 0.0
	_face(extra)
	var z0: float = car.to_local(p.global_position).z
	Input.action_press("ui_up")
	for i in 20:
		_face(extra); await physics_frame
	Input.action_release("ui_up")
	if car.to_local(p.global_position).z < z0: extra = PI
	await _w(6)
	return extra
func _run(tag: String) -> void:
	var extra: float = await _board(1)
	var start: int = t._ride_car
	var lowest := 0.0
	Input.action_press("ui_up")
	for i in 300:
		_face(extra)
		t.step(1.0 / 60.0)
		await physics_frame
		var c2: Node3D = t._cars[t._ride_car]
		lowest = minf(lowest, (c2.to_local(p.global_position)).y - 1.10)
	Input.action_release("ui_up")
	await _w(10)
	var in_car := -1
	for i in t._cars.size():
		var lo2: Vector3 = (t._cars[i] as Node3D).to_local(p.global_position)
		if absf(lo2.z) < t.car_len * 0.5 - 0.1 and absf(lo2.x) < 1.42: in_car = i
	var ok: bool = in_car > start and lowest > -0.5
	print("GW %-9s car %d -> %d (ride_car %d), lowest %.2f under the floor, local=%s  %s" % [tag, start, in_car, t._ride_car, lowest, str((t._cars[t._ride_car] as Node3D).to_local(p.global_position)), "PASS" if ok else "FAIL"])
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(10)
	t = m.train; p = m.player
	t.set_process(false); t.set_physics_process(false)
	t.dir = -1.0; t.z = 30.0; t.dwell = 0.0; t._armed = false; t.phase = "run"; t._place()
	await _w(6)
	await _run("straight")
	t._riding = false
	t.dir = 1.0; t.z = 200.0; t.dwell = 0.0; t._armed = false; t.phase = "run"; t._place()
	await _w(6)
	await _run("curve")
	quit()
