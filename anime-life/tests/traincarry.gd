extends SceneTree
# Where can the player stand in a moving train and stay aboard? Mid-car, hard against an end wall, and in the
# gangway over the coupling between two cars. A rider that is not detected falls through to the ground.
var m
var t
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(8)
	t = m.train; p = m.player
	t.set_process(false); t.set_physics_process(false)
	t.dir = -1.0; t.z = 30.0; t.dwell = 0.0; t._armed = false; t.phase = "run"; t._place()
	await _w(4)
	var car: Node3D = t._cars[2]
	var cases := {
		"mid": Vector3(0.0, 1.10, 0.0),
		"endwall": Vector3(0.0, 1.10, t.car_len * 0.5 - 0.12),
		"gangway": Vector3(0.0, 1.10, t.car_len * 0.5 + t.car_gap * 0.5),
	}
	for k in cases:
		var local: Vector3 = cases[k]
		p.teleport(car.to_global(local) + Vector3(0, 0.6, 0))
		t._riding = false
		t._ride_car = 0
		await _w(20)
		var y0: float = p.global_position.y
		for i in 120:
			t.step(1.0 / 60.0)
			await physics_frame
		# measured against the car he is actually standing in (the nearest one), in that car's own space
		var off := Vector3(1e9, 1e9, 1e9)
		for c in t._cars:
			var lo: Vector3 = (c as Node3D).to_local(p.global_position)
			if absf(lo.z) < absf(off.z): off = lo
		var on_floor: bool = absf(off.y - 1.10) < 0.4
		var in_body: bool = absf(off.x) <= 1.42 and absf(off.z) <= t.car_len * 0.5 - 0.15
		print("TC %-8s world_dy=%.2f nearest-car local=%.2f,%.2f,%.2f on_floor=%s in_body=%s riding=%s  %s" % [k, p.global_position.y - y0, off.x, off.y, off.z, str(on_floor), str(in_body), str(t.is_riding()), "PASS" if (on_floor and in_body) else "FAIL"])
	# client case: the host owns the movement and this set only plays it back through apply_net (net_driven)
	t.net_driven = true
	t.set_process(true)
	p.teleport(car.to_global(Vector3(0.0, 1.10, 0.0)) + Vector3(0, 0.6, 0))
	t._riding = false; t._ride_car = 0
	await _w(20)
	var zz: float = t.z
	for i in 120:
		zz -= 0.20
		t.apply_net({"z": zz, "dir": -1.0, "dwell": 0.0, "doors": false, "eb": false, "phase": "run"})
		await physics_frame
	var off2 := Vector3(1e9, 1e9, 1e9)
	for c in t._cars:
		var lo2: Vector3 = (c as Node3D).to_local(p.global_position)
		if absf(lo2.z) < absf(off2.z): off2 = lo2
	var ok2: bool = absf(off2.y - 1.10) < 0.4 and absf(off2.x) <= 1.42 and absf(off2.z) <= t.car_len * 0.5 - 0.15
	# reversal at the end of the line: the set flips dir and every car jumps to the other heading
	t.net_driven = false
	t.set_process(false)
	t.dir = -1.0; t.z = t._path[0][0] + 3.0; t.dwell = 0.0; t._armed = false; t.phase = "run"; t._place()
	await _w(4)
	p.teleport((t._cars[2] as Node3D).to_global(Vector3(0.0, 1.10, 0.0)) + Vector3(0, 0.6, 0))
	t._riding = false; t._ride_car = 0
	await _w(20)
	for i in 120:
		t.step(1.0 / 60.0)
		await physics_frame
	var off3 := Vector3(1e9, 1e9, 1e9)
	for c in t._cars:
		var lo3: Vector3 = (c as Node3D).to_local(p.global_position)
		if absf(lo3.z) < absf(off3.z): off3 = lo3
	var ok3: bool = absf(off3.y - 1.10) < 0.4 and absf(off3.x) <= 1.42 and absf(off3.z) <= t.car_len * 0.5 - 0.15
	print("TC reversal dir=%.0f local=%.2f,%.2f,%.2f riding=%s  %s" % [t.dir, off3.x, off3.y, off3.z, str(t.is_riding()), "PASS" if ok3 else "FAIL"])
	print("TC client   net_driven local=%.2f,%.2f,%.2f riding=%s  %s" % [off2.x, off2.y, off2.z, str(t.is_riding()), "PASS" if ok2 else "FAIL"])
	quit()
