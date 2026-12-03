extends SceneTree
# House c stairs: walk from the ground floor up Hotaru's 15-tread stair onto the second-floor slab and back down, plus collider heights along the route.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _floor(at: Vector3, top := 50.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, top, 0), at + Vector3(0, -50, 0))
	var r: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if not r.is_empty() else -999.0
func _until(action: String, cond: Callable, maxf: int) -> void:
	Input.action_press(action)
	var n := 0
	while n < maxf and not cond.call():
		await physics_frame; n += 1
	Input.action_release(action)
	await _w(8)
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(12)
	p = m.player; var fails := 0
	var cx := -622.1; var cz := -129.1   # first house c lot (WH004), yaw 0, so local = world - centre
	# collider heights: ramp mid, slab, and the stair well left open
	var rm: float = _floor(Vector3(cx - 2.0, 0, cz + 2.4))
	print("SC ramp mid y ", snappedf(rm, 0.01), " ", "ok" if rm > 1.3 and rm < 1.8 else "BAD"); fails += 0 if rm > 1.3 and rm < 1.8 else 1
	var sl: float = _floor(Vector3(cx + 2.0, 0, cz + 0.0))
	print("SC slab y ", snappedf(sl, 0.01), " ", "ok" if absf(sl - 2.95) < 0.05 else "BAD"); fails += 0 if absf(sl - 2.95) < 0.05 else 1
	var he: float = _floor(Vector3(cx + 2.0, 0, cz - 3.0))
	print("SC slab back y ", snappedf(he, 0.01), " ", "ok" if absf(he - 2.95) < 0.05 else "BAD"); fails += 0 if absf(he - 2.95) < 0.05 else 1
	# walk up: from the ground floor at the foot of the stair, +X
	p.teleport(Vector3(cx - 3.9, 0.55, cz + 2.4)); p.yaw = -PI / 2.0; await _w(20)
	var y0: float = p.global_position.y
	await _until("ui_up", func(): return p.global_position.x > cx + 0.6, 240)
	var top: Vector3 = p.global_position
	var up_ok: bool = y0 > 0.2 and y0 < 0.6 and top.y > 2.85 and top.y < 3.15 and absf(top.z - (cz + 2.4)) < 0.5
	print("SC walk up: y ", snappedf(y0, 0.01), " -> ", top, " ", "PASS" if up_ok else "FAIL"); if not up_ok: fails += 1
	# walk on across the slab
	await _until("ui_up", func(): return p.global_position.x > cx + 2.6, 120)
	var onslab: Vector3 = p.global_position
	var slab_ok: bool = onslab.y > 2.85 and onslab.y < 3.15 and onslab.x > cx + 2.4
	print("SC across slab at ", onslab, " ", "PASS" if slab_ok else "FAIL"); if not slab_ok: fails += 1
	# walk back down: -X to the foot
	p.yaw = PI / 2.0
	await _until("ui_up", func(): return p.global_position.x < cx - 3.6, 300)
	var foot: Vector3 = p.global_position
	var dn_ok: bool = foot.y > 0.15 and foot.y < 0.45 and foot.x < cx - 3.5
	print("SC walk down to ", foot, " ", "PASS" if dn_ok else "FAIL"); if not dn_ok: fails += 1
	print("SC DONE fails=", fails)
	quit()
