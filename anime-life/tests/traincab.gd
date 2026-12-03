extends SceneTree
# Cab controls: the HUD only shows inside the cab zone of the lead car, and every button moves the train.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var p = m.player
	var t = m.train
	t.set_process(false)
	t.dir = -1.0; t.z = t.stop_z_for(-1.0); t._place()
	var cab = m.train_cab
	var ok := true
	print("XX buttons ", cab._btns.size(), " icons ", cab._btns.map(func(b): return b.texture_normal != null))
	ok = ok and cab._btns.size() == 10
	for b in cab._btns:
		ok = ok and b.texture_normal != null and b.texture_pressed != null
	# inside the cab
	var lead: Node3D = t._cars[0]
	var cab_pos: Vector3 = lead.to_global(Vector3(-0.4, 1.6, -7.6))
	p.teleport(cab_pos)
	for i in 6: await physics_frame
	for i in 6: await process_frame
	print("XX in cab: active=", cab.active, " panel=", cab.panel.visible, " player=", p.global_position)
	ok = ok and cab.active and cab.panel.visible
	# horn
	cab._btns[0].emit_signal("pressed")
	print("XX horns ", t.horns)
	ok = ok and t.horns == 1
	# doors
	cab._btns[1].emit_signal("pressed")
	print("XX doors after open ", t.doors_open, " flags ", t.car_doors)
	ok = ok and t.doors_open
	cab._btns[2].emit_signal("pressed")
	print("XX doors after close ", t.doors_open)
	ok = ok and not t.doors_open
	# throttle
	var s0: float = t.speed_mul
	cab._btns[4].emit_signal("pressed")
	print("XX speed_mul ", s0, " -> ", t.speed_mul)
	ok = ok and t.speed_mul > s0
	# emergency brake holds the set (away from the end of the path, so movement is possible)
	t.z = 60.0; t.dir = -1.0
	cab._btns[3].emit_signal("toggled", true)
	var z0: float = t.z
	t.step(1.0)
	print("XX eb=", t.eb, " z ", z0, " -> ", t.z)
	ok = ok and t.eb and absf(t.z - z0) < 0.001
	cab._btns[3].emit_signal("toggled", false)
	t.dwell = 0.0
	t._armed = false
	t.step(1.0)
	ok = ok and absf(t.z - z0) > 0.001
	# outside the cab
	p.teleport(Vector3(-5.4, -2.3, 30.0))
	for i in 6: await physics_frame
	for i in 6: await process_frame
	print("XX outside: active=", cab.active)
	ok = ok and not cab.active
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
