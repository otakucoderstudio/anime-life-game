extends SceneTree
# Home v3: walk (real physics) from the spawn to the stairs trigger, climb, flood fill upstairs, walk back down, print draws/prims.
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m); Input.action_press("ui_accept")  # doors open on tap/accept now; held so the walk tests keep entering
	for i in 5: await process_frame
	var dr = null
	for d in m.doors:
		if d.kind == "home": dr = d
	m.player.global_position = Vector3(dr.p[0], 0.1, dr.p[2])
	for i in 4: await physics_frame
	print("HOME entered=", m.inside_kind == "home")
	var it = m.interior; var org: Vector3 = it.global_position
	# walk: spawn (0,-2.3) -> east of stairs. Path: north to z=-0.8, then west to x=-3.0
	var pl = m.player
	var fails := 0
	var wps := [Vector3(0, 0, -1.5), Vector3(-3.0, 0, -1.5), Vector3(-3.0, 0, -0.8)]
	var wi := 0
	var n := 0
	while not it.upstairs and n < 900 and wi < wps.size():
		var lp: Vector3 = pl.global_position - org
		var d3: Vector3 = wps[wi] - lp; d3.y = 0
		if d3.length() < 0.15: wi += 1; continue
		var want := Vector2(d3.x, d3.z).normalized()
		pl.yaw = atan2(-want.x, -want.y)
		Input.action_press("ui_up")
		await physics_frame; n += 1
	while not it.upstairs and n < 900:
		await physics_frame; n += 1
	Input.action_release("ui_up")
	print("HOME climb started upstairs=", it.upstairs, " frames=", n, " pos=", pl.global_position - org)
	for i in 100: await physics_frame
	var up: Vector3 = pl.global_position - org
	print("HOME after climb pos=", up, " climbing=", it.climbing)
	if up.y < 2.7 or it.climbing: fails += 1
	# flood fill upstairs
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.3; cap.height = 1.7
	q.shape = cap; q.exclude = [pl.get_rid()]
	var step := 0.1; var hx := 4.3; var hz := 3.0
	var nx := int(hx * 2 / step); var nz := int(hz * 2 / step)
	var free := {}
	for ix in nx:
		for iz in nz:
			q.transform = Transform3D(Basis(), org + Vector3(-hx + (ix + 0.5) * step, 2.84 + 0.95 + 0.05, -hz + (iz + 0.5) * step))
			if space.intersect_shape(q, 1).is_empty(): free[Vector2i(ix, iz)] = true
	var start := Vector2i(int((-3.8 + hx) / step), int((1.9 + hz) / step))
	var seen := {start: true}; var st := [start]
	while not st.is_empty():
		var c: Vector2i = st.pop_back()
		for dd in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
			var nn: Vector2i = c + (dd as Vector2i)
			if free.has(nn) and not seen.has(nn): seen[nn] = true; st.append(nn)
	print("HOME upper free=", free.size(), " reached=", seen.size(), " start_free=", free.has(start))
	# which regions: bedroom centre, closet, landing
	for nm in {"bedroom": Vector2(2.0, 0.0), "closet": Vector2(-2.5, -2.0), "landing": Vector2(-2.0, 2.0), "bedroom_bed_side": Vector2(1.0, 0.8)}:
		var pt: Vector2 = {"bedroom": Vector2(2.0, 0.0), "closet": Vector2(-2.5, -2.0), "landing": Vector2(-2.0, 2.0), "bedroom_bed_side": Vector2(1.0, 0.8)}[nm]
		var cell := Vector2i(int((pt.x + hx) / step), int((pt.y + hz) / step))
		print("HOME region ", nm, " reached=", seen.has(cell), " free=", free.has(cell))
	# walk back down: stand at the landing, walk toward the stair top
	pl.global_position = org + Vector3(-2.2, 2.9, 1.9)
	pl.velocity = Vector3.ZERO
	for i in 10: await physics_frame
	pl.yaw = atan2(1.0, 0.0)  # face -X
	Input.action_press("ui_up")
	n = 0
	while it.upstairs and n < 300:
		await physics_frame; n += 1
	Input.action_release("ui_up")
	for i in 100: await physics_frame
	var dn: Vector3 = pl.global_position - org
	print("HOME descended=", not it.upstairs, " frames=", n, " pos=", dn)
	if it.upstairs or dn.y > 0.5: fails += 1
	# ground flood fill + exit
	m.player.global_position = org + Vector3(0, 0.1, -2.3)
	for i in 4: await physics_frame
	var rs := RenderingServer
	await process_frame; await process_frame
	print("HOME draws(ground only)=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	it._set_upstairs(true); await process_frame; await process_frame
	print("HOME draws(upstairs)=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit(1 if fails > 0 else 0)
