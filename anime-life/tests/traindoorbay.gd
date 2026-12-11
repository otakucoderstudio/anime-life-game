extends SceneTree
# Finding 1 of the 3 static review: a bay may open only if that bay itself is over the platform.
# The set is 65.2 m against a 36 m deck, so at S2 the sleep car has one bay on the deck and three over the
# track bed. Before this a whole car opened when any one bay was at the deck.
var m
var t
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(10)
	t = m.train; p = m.player
	t.z = 14.4
	t.dir = 1.0
	t._place()
	await _w(2)
	t._set_doors(true)
	var d0: float = float(t.deck[0]); var d1: float = float(t.deck[1])
	print("DB deck=[%.2f, %.2f] z=%.2f cars=%d" % [d0, d1, t.z, t._cars.size()])
	var bad := 0
	var mixed := 0
	for i in t._cars.size():
		var car: Node3D = t._cars[i]
		var flags: Array = t.bay_open[i] if i < t.bay_open.size() else []
		var bays: Array = t._bays[i] if i < t._bays.size() else []
		var line := "DB car %d centre=%.2f:" % [i, t.car_world_z(i)]
		var opened := 0
		for bi in bays.size():
			var b: Dictionary = bays[bi]
			var bz: float = car.to_global(Vector3(0.0, 0.0, (float(b.z0) + float(b.z1)) * 0.5)).z
			var on: bool = bz > d0 and bz < d1
			var fl: bool = bi < flags.size() and bool(flags[bi])
			line += " [z%.2f %s %s]" % [bz, str(b.side), "OPEN" if fl else "shut"]
			if fl: opened += 1
			if fl and not on:
				bad += 1
				print("DB FAIL open bay past the deck: car %d bay %d at z %.2f" % [i, bi, bz])
		if opened > 0 and opened < bays.size(): mixed += 1
		print(line)
	print("DB cars with a partial bay set: %d, open-bays-off-deck: %d" % [mixed, bad])
	# step out of the sleep car: the body must land on the hall floor, not past it
	var target := -1
	for i in t._cars.size():
		var flags2: Array = t.bay_open[i] if i < t.bay_open.size() else []
		var any := false
		for f in flags2:
			if bool(f): any = true
		if any: target = i; break
	if target >= 0:
		var car2: Node3D = t._cars[target]
		p.teleport(car2.to_global(Vector3(0.0, 1.10, 0.0)))
		t._riding = true
		t._ride_car = target
		t._ride_local = Vector3(0.0, 1.10, 0.0)
		t._ride_world = car2.to_global(t._ride_local)
		if p.get("riding") != null: p.riding = true
		print("DB can_get_off=%s car=%d" % [str(t.can_get_off()), target])
		t.get_off()
		await _w(2)
		var pp: Vector3 = p.global_position
		print("DB got off at x=%.2f y=%.2f z=%.2f (deck z [%.2f, %.2f]) on_deck=%s" % [pp.x, pp.y, pp.z, d0, d1, str(pp.z > d0 and pp.z < d1)])
	quit()
