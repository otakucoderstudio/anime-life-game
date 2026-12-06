extends SceneTree
# Does a knocked body fall, stay on the floor, and stop? Measures the hips body height and the skeleton pose it writes
# back, the physics cost while it simulates, and that the cost returns to zero when it settles.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/ragdolltest.gd
var m
var ch
var sk
var rd
var hips := 0

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 4: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 12: await process_frame
	var room: Node3D = m.interior
	var org: Vector3 = room.global_position
	ch = load("res://actors/character.gd").new()
	room.add_child(ch)
	if not ch.setup(1.0, "res_shopworker"):
		print("NO BODY"); quit(); return
	ch.global_position = org + Vector3(0.6, 0.0, -1.2)
	for i in 6: await physics_frame
	for n in ch.find_children("*", "Skeleton3D", true, false): sk = n
	hips = sk.find_bone("J_Bip_C_Hips")
	print("standing: body_y=", "%.3f" % _body_y(), " pose_y=", "%.3f" % _pose_y())

	rd = load("res://world/ragdoll.gd").new()
	ch.add_child(rd)
	var ok: bool = rd.build(ch)
	print("ragdoll built=", ok, " bodies=", rd.body_count())
	if not ok: quit(); return

	var before := int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	rd.knock(Vector3(0, 0, 1), 3.0)
	var peak_ms := 0.0
	var peak_objs := 0
	var marks := {10: "f10", 30: "f30", 60: "f60", 90: "f90", 120: "f120", 140: "f140"}
	for i in 141:
		await physics_frame
		peak_ms = maxf(peak_ms, float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0)
		peak_objs = maxi(peak_objs, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
		if marks.has(i):
			print(marks[i], " body_y=", "%.3f" % _body_y(), " pose_y=", "%.3f" % _pose_y(), " running=", rd.running)
	print("COST before_objects=", before, " peak_objects=", peak_objs, " peak_physics_ms=", "%.3f" % peak_ms)
	for i in 8: await physics_frame
	print("settled: running=", rd.running, " objects=", int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
		" body_y=", "%.3f" % _body_y(), " pose_y=", "%.3f" % _pose_y())
	quit()

func _body_y() -> float:
	for pb in ch.find_children("*", "PhysicalBone3D", true, false):
		if String(pb.bone_name).ends_with("Hips"): return (pb as Node3D).global_position.y
	return -99.0

func _pose_y() -> float:
	return (sk.global_transform * sk.get_bone_global_pose(hips)).origin.y
