extends SceneTree
# Does a settled ragdoll end up inside furniture or a wall? Knocks the resident straight at the cafe counter, then
# reports how many simulated bodies end up inside the counter's own collider box or outside the room's inner bounds.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/ragdollwall.gd
var m
var ch
var sk

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 4: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 12: await process_frame
	var room: Node3D = m.interior
	# the counter: the widest box collider in the room
	var counter: AABB = AABB()
	var best := 0.0
	for n in room.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if cs.shape is BoxShape3D:
			var b: Vector3 = (cs.shape as BoxShape3D).size
			if b.x > best and b.y > 0.85 and b.y < 1.2 and b.z < 1.0:
				best = b.x
				counter = cs.global_transform * AABB(-b * 0.5, b)
	print("counter box: pos=", counter.position, " size=", counter.size)
	ch = load("res://actors/character.gd").new()
	room.add_child(ch)
	if not ch.setup(1.0, "res_shopworker"):
		print("NO BODY"); quit(); return
	# stand 0.75 m in front of the counter face, facing it
	var face_z: float = counter.position.z + counter.size.z * 0.5
	ch.global_position = Vector3(counter.position.x + 0.4, 0.0, face_z + 0.75)
	ch.rotation.y = PI
	for i in 8: await physics_frame
	var rd = load("res://world/ragdoll.gd").new()
	ch.add_child(rd)
	print("built=", rd.build(ch), " bodies=", rd.body_count())
	rd.knock(Vector3(0, 0, -1), 3.2)
	for i in 150: await physics_frame
	var inside := 0
	var outside := 0
	var worst := 0.0
	for pb in ch.find_children("*", "PhysicalBone3D", true, false):
		var p: Vector3 = (pb as Node3D).global_position
		if counter.has_point(p): inside += 1
		var lp: Vector3 = p - room.global_position
		if absf(lp.x) > room.hx or absf(lp.z) > room.hz: outside += 1

		worst = minf(worst, p.z - face_z)
	print("settled: bodies inside counter=", inside, " outside room=", outside, " deepest past counter face=", "%.3f" % worst)
	var hip_y := 0.0
	for pb in ch.find_children("*", "PhysicalBone3D", true, false):
		if String(pb.bone_name).ends_with("Hips"): hip_y = (pb as Node3D).global_position.y
	print("hips y=", "%.3f" % hip_y)
	quit()
