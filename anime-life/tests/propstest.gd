extends SceneTree
# Verifies world/props.gd in the running scene: does a room get its loose objects, do they sleep untouched, does a
# walking player knock one, how far does it travel, does it stop (not slide like ice), and does it sleep again.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/propstest.gd
var m
var room

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 4: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 10: await process_frame
	room = m.interior
	var pn: Node = room.get_node_or_null("Props")
	print("props node=", pn != null, " count=", (pn.props.size() if pn != null else 0), " rigid_in_room=", _count(room, "RigidBody3D"))
	if pn == null or pn.props.is_empty():
		print("NO PROPS"); quit(); return
	for pr in pn.props:
		print("  prop mass=", "%.2f" % pr.body.mass, " pos=", pr.body.position)

	# ---- do they settle on their own? an untouched room has to cost the physics server nothing
	for i in 60: await physics_frame
	var asleep := 0
	for pr in pn.props:
		if pr.body.sleeping: asleep += 1
	print("SETTLE sleeping=", asleep, "/", pn.props.size(), " active_objects=", int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))

	# ---- the visual: the prop where it stands, before anything touches it
	var body: RigidBody3D = pn.props[0].body
	var home: Vector3 = body.global_position
	_face(home, 1.5)
	for i in 4: await process_frame
	_shot("props_before")

	# ---- walk into it: the same input path a player uses (touch.move), not a hand-applied impulse
	m.player.teleport(Vector3(home.x, 0.1, home.z - 1.2))
	for i in 3: await physics_frame
	m.player.yaw = PI                      # forward is (-sin yaw, -cos yaw): PI faces +Z, at the prop
	m.player.touch.move = Vector2(0, -1)
	var t0 := Time.get_ticks_msec()
	for i in 40: await physics_frame
	m.player.touch.move = Vector2.ZERO
	var moved: Vector3 = body.global_position - home
	print("BUMP moved=", "%.3f" % moved.length(), " m (dz=", "%.3f" % moved.z, " dy=", "%.3f" % moved.y, ") player=", m.player.global_position)

	# ---- does it come to rest, and how far does it keep going after the player stops
	var p0: Vector3 = body.global_position
	var rested := -1
	for i in 90:
		await physics_frame
		if body.sleeping:
			rested = i; break
	var drift: float = (body.global_position - p0).length()
	print("REST sleeping_after_frames=", rested, " drift_after_release=", "%.3f" % drift, " final=", body.global_position)
	_face(body.global_position, 1.5)
	for i in 4: await process_frame
	_shot("props_after")

	# ---- cost: a settled room should cost the physics server nothing
	for i in 30: await physics_frame
	var objs := 0
	var phys := 0.0
	for i in 12:
		await process_frame
		objs = maxi(objs, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
		phys = maxf(phys, float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)))
	print("COST idle active_objects=", objs, " physics_ms=", "%.3f" % (phys * 1000.0), " elapsed_ms=", Time.get_ticks_msec() - t0)
	quit()

func _face(at: Vector3, back: float) -> void:
	m.player.teleport(Vector3(at.x, 0.1, at.z - back))
	var look: Vector3 = at - m.player.global_position
	m.player.yaw = atan2(-look.x, -look.z)
	m.player.pitch = -0.25

func _shot(name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png("/tmp/al/anime-life/%s.png" % name)
	print("shot ", name)

func _count(n: Node, t: String) -> int:
	var k := 0
	if n.is_class(t): k += 1
	for c in n.get_children(): k += _count(c, t)
	return k
