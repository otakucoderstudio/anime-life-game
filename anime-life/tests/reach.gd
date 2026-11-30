extends SceneTree
# Flood fill (10 cm grid, capsule r=0.35) inside every interior from the spawn point.
# Reports reached area, whether the exit door cell is reached, and free cells that are not reachable.
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m); Input.action_press("ui_accept")  # doors open on tap/accept now; held so the walk tests keep entering
	for i in 5: await process_frame
	m.player.set_physics_process(false)
	for dr in m.doors:
		m.player.global_position = Vector3(dr.p[0], 0.1, dr.p[2])
		for i in 4: await process_frame
		if m.inside_kind != dr.kind: print("REACH ", dr.kind, " could not enter"); continue
		var sp: Dictionary = m.interior_specs[dr.kind]
		print("SPEC ", dr.kind, " ", sp)
		var org: Vector3 = m.interior.global_position
		var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
		var q := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new(); cap.radius = 0.3; cap.height = 1.7
		q.shape = cap; q.collision_mask = 0xFFFFFFFF; q.exclude = [m.player.get_rid()]
		var step := 0.1
		var nx := int((float(sp.hx) * 2.0) / step); var nz := int((float(sp.hz) * 2.0) / step)
		var free := {}
		for ix in nx:
			for iz in nz:
				var p := org + Vector3(-float(sp.hx) + (ix + 0.5) * step, 0.95, -float(sp.hz) + (iz + 0.5) * step)
				q.transform = Transform3D(Basis(), p)
				if space.intersect_shape(q, 1).is_empty(): free[Vector2i(ix, iz)] = true
		var start := Vector2i(int((float(sp.door_x) + float(sp.hx)) / step), int(0.7 / step))
		if not free.has(start):
			var pp := org + Vector3(-float(sp.hx) + (start.x + 0.5) * step, 0.95, -float(sp.hz) + (start.y + 0.5) * step)
			q.transform = Transform3D(Basis(), pp)
			var hits := space.intersect_shape(q, 4)
			var who := []
			for h in hits: who.append((h.collider as Node3D).global_position - org)
			print("REACH ", dr.kind, " spawn cell is blocked at ", pp - org, " by ", who)
			m.player.global_position = org + Vector3(sp.door_x, 0.1, -float(sp.hz) + 0.2)
			for i in 4: await process_frame
			continue
		var seen := {start: true}; var stack := [start]
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
				var n: Vector2i = c + (d as Vector2i)
				if free.has(n) and not seen.has(n): seen[n] = true; stack.append(n)
		if seen.size() < free.size():
			var mnx := 1e9; var mxx := -1e9; var mnz := 1e9; var mxz := -1e9
			for c: Vector2i in free:
				if seen.has(c): continue
				var wx: float = -float(sp.hx) + (c.x + 0.5) * step; var wz: float = -float(sp.hz) + (c.y + 0.5) * step
				mnx = minf(mnx, wx); mxx = maxf(mxx, wx); mnz = minf(mnz, wz); mxz = maxf(mxz, wz)
			print("UNREACHED ", dr.kind, " x ", mnx, "..", mxx, " z ", mnz, "..", mxz)
		var exit_cell := Vector2i(int((float(sp.door_x) + float(sp.hx)) / step), int(0.2 / step))
		var exit_ok := false
		for dz in range(0, 6):
			if seen.has(exit_cell + Vector2i(0, dz)): exit_ok = true
		print("REACH %s free=%d reached=%d (%.0f%%) exit_reachable=%s" % [dr.kind, free.size(), seen.size(), 100.0 * seen.size() / max(free.size(), 1), exit_ok])
		m.player.global_position = org + Vector3(sp.door_x, 0.1, -float(sp.hz) + 0.2)
		for i in 4: await process_frame
	quit()
