extends SceneTree
# Physics diagnosis for item four. Measures, in the running scene, what the player is actually blocked by, what the
# people are blocked by (nothing), what loose objects exist (none), and what the physics server costs per frame today.
# Run small so the software rasterizer does not dominate the clock:
#   xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/physdiag.gd
var m
var room

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 4: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 10: await process_frame
	room = m.interior
	print("T+", Time.get_ticks_msec(), " in room, room=", room != null)

	# ---- 1. what is solid in this room, and what loose objects exist anywhere
	var statics: Array = []
	if room != null: _walk(room, statics)
	print("static_bodies_in_room=", statics.size(), " rigid_bodies_whole_scene=", _count_type(m, "RigidBody3D"), " character_bodies=", _count_type(m, "CharacterBody3D"))

	# ---- 2. the counter: is the player blocked by it, and where does it stop
	var counter: Node3D = null
	for s in statics:
		var sz := _size(s)
		if sz.y > 0.7 and sz.y < 1.4 and sz.x > 3.0 and sz.z > 0.3 and sz.z < 1.0:
			counter = s; break
	if counter == null:
		print("NO COUNTER FOUND")
	else:
		var csz := _size(counter)
		var front_z: float = counter.global_position.z - csz.z * 0.5
		print("counter pos=", counter.global_position, " size=", csz, " front_face_z=", "%.3f" % front_z)
		var best := -1.0
		for i in 60:
			var d := 2.5 - float(i) * 0.05
			m.player.teleport(Vector3(counter.global_position.x, 0.1, front_z - d))
			if m.player.test_move(m.player.global_transform, Vector3(0, 0, 0.30)):
				best = d; break
		print("PLAYER closest approach to the counter face = ", "%.2f" % best, " m, capsule radius ", "%.3f" % _radius(m.player), " -> ", ("blocked" if best > 0.0 else "WALKS THROUGH"))

	# ---- 3. does a person have anything to be blocked by
	var ped: Node3D = load("res://actors/character.gd").new()
	(room if room != null else m).add_child(ped)
	var ok: bool = ped.setup(1.0, "res_olderwoman")
	await process_frame
	var shapes := 0
	for c in ped.get_children():
		if c is CollisionObject3D or c is CollisionShape3D: shapes += 1
	print("PEDESTRIAN setup=", ok, " collision_nodes=", shapes, " -> ", ("no collider: nothing can block it" if shapes == 0 else "has a collider"))

	# ---- 4. what physics costs today
	var t0 := Time.get_ticks_usec()
	var frames := 0
	var pairs := 0
	var objs := 0
	var phys := 0.0
	for i in 20:
		await process_frame
		frames += 1
		pairs = maxi(pairs, int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
		objs = maxi(objs, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
		phys = maxf(phys, float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)))
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / float(maxi(frames, 1))
	print("COST frame_ms=", "%.1f" % ms, " physics_active_objects=", objs, " collision_pairs=", pairs, " physics_ms=", "%.3f" % (phys * 1000.0), " tier=", root.get_node("Quality").cfg().name)
	print("T+", Time.get_ticks_msec(), " done")
	quit()

func _walk(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is StaticBody3D: out.append(c)
		_walk(c, out)

func _count_type(n: Node, t: String) -> int:
	var k := 0
	if n.is_class(t): k += 1
	for c in n.get_children(): k += _count_type(c, t)
	return k

func _size(b: Node) -> Vector3:
	for c in b.get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D: return c.shape.size
	return Vector3.ZERO

func _radius(p: Node) -> float:
	for c in p.get_children():
		if c is CollisionShape3D and c.shape is CapsuleShape3D: return c.shape.radius
	return -1.0
