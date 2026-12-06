extends SceneTree
# Ragdoll probe: what bones does a resident actually have, and does PhysicalBoneSimulator3D work in this build and this
# renderer? Nothing is installed into the game - this only finds out what the ground is like before writing any of it.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/ragdollprobe.gd
func _initialize():
	var inst: Node3D = load("res://assets/models/chars/resident_olderwoman.glb").instantiate()
	root.add_child(inst)
	for i in 3: await process_frame
	var sk: Skeleton3D = null
	for n in inst.find_children("*", "Skeleton3D", true, false): sk = n
	if sk == null:
		print("NO SKELETON"); quit(); return
	print("bones=", sk.get_bone_count())
	var names: Array = []
	for i in sk.get_bone_count(): names.append(sk.get_bone_name(i))
	print("first16=", names.slice(0, 16))
	for want in ["J_Bip_C_Hips", "J_Bip_C_Spine", "J_Bip_C_Chest", "J_Bip_C_Head", "J_Bip_L_UpperLeg", "J_Bip_R_UpperLeg", "J_Bip_L_LowerLeg", "J_Bip_R_LowerLeg"]:
		print("  bone ", want, " index=", sk.find_bone(want))

	# a simulator with three bodies, to see the API and the cost
	var sim := PhysicalBoneSimulator3D.new()
	sk.add_child(sim)
	var made := 0
	for want in ["J_Bip_C_Hips", "J_Bip_C_Chest", "J_Bip_C_Head"]:
		var bi := sk.find_bone(want)
		if bi < 0: continue
		var pb := PhysicalBone3D.new()
		pb.bone_name = want
		var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
		cap.radius = 0.09; cap.height = 0.24; cs.shape = cap
		pb.add_child(cs)
		sim.add_child(pb)
		made += 1
	print("physical bones made=", made)
	var t0 := Time.get_ticks_usec()
	sim.physical_bones_start_simulation()
	var y0: float = inst.global_position.y
	for i in 40: await physics_frame
	var bodies := 0
	for n in sk.find_children("*", "PhysicalBone3D", true, false): bodies += 1
	print("after 40 physics frames: bodies=", bodies, " active_objects=", int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
		" physics_ms=", "%.3f" % (float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0),
		" elapsed_ms=", (Time.get_ticks_usec() - t0) / 1000, " inst_y=", "%.3f" % inst.global_position.y, " (started ", "%.3f" % y0, ")")
	sim.physical_bones_stop_simulation()
	for i in 5: await physics_frame
	print("stopped: active_objects=", int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
	quit()
