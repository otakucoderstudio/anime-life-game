extends SceneTree
# open checkpoint at x -565 on the highway: the four boom arms stand vertical at their pivots (lane centres, world z 245.4 / 240.2 / 229.8 / 224.6),
# so each lane is walked beside the post, and the post itself blocks the centre line.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _floor(at: Vector3, top := 5.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, top, 0), at + Vector3(0, -20, 0))
	var r: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if not r.is_empty() else -999.0
func _until(cond: Callable, maxf: int) -> void:
	Input.action_press("ui_up")
	var n := 0
	while n < maxf and not cond.call():
		await physics_frame; n += 1
	Input.action_release("ui_up")
	await _w(6)
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(12)
	p = m.player; var fails := 0
	for lane in [["inner_n", 240.2], ["inner_s", 229.8], ["outer_n", 245.4], ["outer_s", 224.6]]:
		for side in [-0.85, 0.85]:
			var z: float = float(lane[1]) + float(side)
			p.teleport(Vector3(-570.0, 0.4, z)); p.yaw = -PI / 2.0; await _w(14)
			await _until(func(): return p.global_position.x > -558.0, 200)
			var q: Vector3 = p.global_position
			var ok: bool = q.x > -558.0 and q.y > -0.2 and q.y < 0.4
			print("CP lane ", lane[0], " z ", snappedf(z, 0.01), " -> ", q, " ", "PASS" if ok else "FAIL"); if not ok: fails += 1
	p.teleport(Vector3(-570.0, 0.4, 240.2)); p.yaw = -PI / 2.0; await _w(14)
	await _until(func(): return p.global_position.x > -556.0, 200)
	var c: Vector3 = p.global_position
	var post_ok: bool = c.x < -566.5
	print("CP raised arm post at the lane centre stops the walk at ", c, " ", "PASS" if post_ok else "FAIL"); if not post_ok: fails += 1
	var dk: float = _floor(Vector3(-565, 0, 240.2))
	print("CP deck y ", snappedf(dk, 0.01), " ", "ok" if absf(dk - 0.05) < 0.06 else "BAD"); fails += 0 if absf(dk - 0.05) < 0.06 else 1
	print("CP DONE fails=", fails)
	quit()
