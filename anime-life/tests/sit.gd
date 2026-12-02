extends SceneTree
# Enters the home, walks next to each chair, taps Sit, checks seated, then stands with move input.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await physics_frame
	m.enter("home", Vector3(0, 0.1, 0))
	for i in 6: await physics_frame
	var pl = m.player; var seats: Array = m.interior.seats
	print("SIT seats found ", seats.size(), " ", seats.map(func(s): return s.id))
	var ok := seats.size() > 0
	for sd in seats:
		var toc: Vector3 = (m.interior.global_position - sd.p); toc.y = 0; pl.teleport(sd.p + toc.normalized() * 0.5 + Vector3(0, 0.1, 0)); for i in 4: await physics_frame
		pl.touch._open = true; for i in 3: await physics_frame
		var s1: bool = pl.sitting; var cy: float = pl.cam.global_position.y - pl.global_position.y
		for i in 20: await physics_frame
		var still: bool = pl.sitting and seats.any(func(q): return pl.global_position.distance_to(Vector3(q.p.x, pl.global_position.y, q.p.z)) < 0.01)
		pl.touch.move = Vector2(0, -1); for i in 4: await physics_frame
		pl.touch.move = Vector2.ZERO; for i in 4: await physics_frame
		var s2: bool = not pl.sitting
		print("SIT ", sd.id, " sat=", s1, " held=", still, " eye=", snappedf(cy, 0.01), " stood=", s2, " pos=", pl.global_position)
		if not (s1 and still and s2): ok = false
	print("SIT ", "PASS" if ok else "FAIL")
	quit()
