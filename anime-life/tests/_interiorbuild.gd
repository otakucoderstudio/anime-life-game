# EVERY INTERIOR KIND MUST BUILD. One assertion per kind, and nothing else: this exists because #570 carried in a load of
# res://world/window_unit.gd, a file the repository does not contain, and every entry into et_house_1_int errored on it.
# Nothing in the gate set builds a room - the collider gate reads mesh and record, the door harness reads mechanisms - so a
# missing file or a null instance at build time passed every check we had. This is the check that fails on it.
#
#   godot --headless --path . -s tests/_interiorbuild.gd
#
# Fails the run (exit 1) on any kind whose build() returns false, whose glb does not resolve, or which leaves a mesh
# instance with no mesh behind, and prints the kind and the reason.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var kinds: Array = m.interior_specs.keys(); kinds.sort()
	var fails := 0
	var t0 := Time.get_ticks_msec()
	for k in kinds:
		var kind := String(k)
		var spec: Dictionary = m.interior_specs[kind]
		var glb := String(spec.get("glb", ""))
		var bad := []
		if glb != "" and not ResourceLoader.exists(glb):
			bad.append("glb does not resolve: %s" % glb)
		var it = load("res://world/interior.gd").new()
		m.add_child(it)
		var ok: bool = false
		if bad.is_empty():
			ok = it.build(kind, spec, m.colliders)
			if not ok: bad.append("build() returned false")
			var nulls := 0
			for n in it.find_children("*", "MeshInstance3D", true, false):
				if (n as MeshInstance3D).mesh == null: nulls += 1
			if nulls > 0: bad.append("%d mesh instance(s) with no mesh" % nulls)
		if bad.is_empty():
			print("INTERIORBUILD ok   %s" % kind)
		else:
			fails += 1
			print("INTERIORBUILD FAIL %s: %s" % [kind, "; ".join(bad)])
		it.queue_free()
		await process_frame
	# A POSITIVE CONTROL IN THE SAME RUN. An instrument that has only ever printed ok is an instrument nobody has tested:
	# a kind pointed at a file that does not exist must fail, or this check cannot see the fault it was built for.
	var it2 = load("res://world/interior.gd").new(); m.add_child(it2)
	var badspec := {"kind": "__selftest_missing_glb", "glb": "res://__no_such_file__.glb", "hx": 3.0, "hz": 3.0, "door_x": 0.0}
	var ok2: bool = it2.build("__selftest_missing_glb", badspec, m.colliders)
	if ok2:
		fails += 1
		print("INTERIORBUILD SELFTEST FAIL: a kind with a glb that does not exist built cleanly, so this check cannot see a missing file")
	else:
		print("INTERIORBUILD SELFTEST ok: a kind with a glb that does not exist is caught")
	it2.queue_free()
	await process_frame
	print("INTERIORBUILD RESULT: %d kind(s), %d failed, %d ms" % [kinds.size(), fails, Time.get_ticks_msec() - t0])
	quit(1 if fails > 0 else 0)
