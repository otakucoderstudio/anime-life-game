extends SceneTree
# School: corridor -> classroom and gym via the east-wall hotspots, flood fill each room, walk back out into the corridor, then out to the street.
func fill(m, kind) -> void:
	var sp: Dictionary = m.interior_specs[kind]
	var org: Vector3 = m.interior.global_position
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.3; cap.height = 1.7
	q.shape = cap; q.exclude = [m.player.get_rid()]
	var step := 0.1
	var nx := int(float(sp.hx) * 2.0 / step); var nz := int(float(sp.hz) * 2.0 / step)
	var free := {}
	for ix in nx:
		for iz in nz:
			q.transform = Transform3D(Basis(), org + Vector3(-float(sp.hx) + (ix + 0.5) * step, 0.95, -float(sp.hz) + (iz + 0.5) * step))
			if space.intersect_shape(q, 1).is_empty(): free[Vector2i(ix, iz)] = true
	var lp: Vector3 = m.player.global_position - org
	var start := Vector2i(int((lp.x + float(sp.hx)) / step), int((lp.z + float(sp.hz)) / step))
	var seen := {start: true}; var st := [start]
	while not st.is_empty():
		var c: Vector2i = st.pop_back()
		for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
			var n: Vector2i = c + (d as Vector2i)
			if free.has(n) and not seen.has(n): seen[n] = true; st.append(n)
	print("SCHOOLFILL ", kind, " start_free=", free.has(start), " free=", free.size(), " reached=", seen.size(), " (", 100 * seen.size() / max(free.size(), 1), "%)")
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m); Input.action_press("ui_accept")  # doors open on tap/accept now; held so the walk tests keep entering
	for i in 5: await process_frame
	var dr = null
	for d in m.doors:
		if d.kind == "school": dr = d
	m.player.global_position = Vector3(dr.p[0], 0.1, dr.p[2])
	for i in 4: await physics_frame
	print("SCHOOL entered=", m.inside_kind == "school", " pos=", m.player.global_position - m.interior.global_position, " door_x=", m.interior_specs["school"].door_x)
	var fails := 0
	var q0 := PhysicsShapeQueryParameters3D.new()
	var cp0 := CapsuleShape3D.new(); cp0.radius = 0.3; cp0.height = 1.7
	q0.shape = cp0; q0.exclude = [m.player.get_rid()]; q0.transform = Transform3D(Basis(), m.interior.global_position + Vector3(0, 0.95, -7.3))
	for h in m.get_world_3d().direct_space_state.intersect_shape(q0, 8):
		var cs = h.collider
		print("OVERLAP ", cs.name, " ", (cs as Node3D).global_position - m.interior.global_position, " ", (cs.get_child(0) as CollisionShape3D).shape.size if cs.get_child_count() > 0 else "")
	fill(m, "school")
	for lk in m.interior_specs["school"].links:
		m.player.global_position = m.interior.global_position + Vector3(lk.x, 0.1, lk.z)
		for i in 6: await physics_frame
		print("SCHOOL link ", lk.kind, " inside=", m.inside_kind, " pos=", m.player.global_position - m.interior.global_position)
		if m.inside_kind != String(lk.kind): fails += 1; continue
		fill(m, String(lk.kind))
		# walk out of the room: player faces the room (yaw PI), ui_down heads for the door wall
		Input.action_press("ui_down")
		var k := 0
		while m.inside_kind == String(lk.kind) and k < 400:
			await physics_frame; k += 1
			if k < 8: print("  w", k, m.player.global_position - (m.interior.global_position if m.interior else Vector3.ZERO), m.inside_kind)
		Input.action_release("ui_down")
		var lp: Vector3 = m.player.global_position - m.interior.global_position
		var qq := PhysicsShapeQueryParameters3D.new()
		var cp := CapsuleShape3D.new(); cp.radius = 0.3; cp.height = 1.7
		qq.shape = cp; qq.exclude = [m.player.get_rid()]; qq.transform = Transform3D(Basis(), m.player.global_position + Vector3(0, 0.85, 0))
		for h in m.get_world_3d().direct_space_state.intersect_shape(qq, 8): print("OVERLAP ", (h.collider as Node3D).global_position, " parent=", (h.collider as Node3D).get_parent().name)
		print("SCHOOL back in ", m.inside_kind, " frames=", k, " pos=", lp)
		if m.inside_kind != "school": fails += 1; continue
		for i in 10:
			await physics_frame
			print("  f", i, m.player.global_position - m.interior.global_position, m.inside_kind, m.player.velocity)
		if m.inside_kind != "school": fails += 1; print("SCHOOL bounced")
	m.player.global_position = m.interior.global_position + Vector3(0, 0.1, -7.6)
	for i in 6: await physics_frame
	print("SCHOOL exit to street=", m.inside_kind == "")
	if m.inside_kind != "": fails += 1
	quit(1 if fails > 0 else 0)
