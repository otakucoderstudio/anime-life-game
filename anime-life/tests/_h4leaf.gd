# H4 LEAF: does the hinge wire reproduce Hotaru's own sign check in the running room?
# Her numbers, on exact v28 2cd9e6fe: hinge (-0.5000, 0.2650, -2.1780) about +Y, -90 deg, free-edge midpoint
# (0.5000, 1.2275, -2.2155) closed -> (-0.4625, 1.2275, -1.1780) open. The check is the transformed point, not an
# opinion about the picture, and it is taken from the leaf's own node in the built room.
extends SceneTree

func _initialize() -> void:
	Engine.max_physics_steps_per_frame = 1
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 30: await physics_frame
	var ff
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	ff._et_interior(3)
	var spec: Dictionary = ff.et_specs()["et_house_4_int"]
	print("=== H4 LEAF PROBE ===")
	print("glb %s sha %s" % [String(spec.get("glb", "")), FileAccess.get_sha256(String(spec.get("glb", "")))])
	var it = load("res://world/interior.gd").new()
	it.position = Vector3(0, 0, 1400)
	root.add_child(it)
	if not it.build("et_house_4_int", spec, {}):
		print("BUILD FAILED"); quit(4); return
	for i: int in 6: await physics_frame
	var leaf: Node3D = it._leaf
	if leaf == null:
		print("NO LEAF NODE BOUND"); quit(5); return
	var free := Vector3(0.5000, 1.2275, -2.2155)
	# THE TICK DRIVES THE LEAF BACK EVERY FRAME. _leaf_tick runs in _process and sets the pose from the player's distance,
	# so a probe that sets the leaf and reads it a frame later reads the tick's pose, not its own. Hold the tick off for
	# the duration of the probe; the numbers below are then the transform's own function of openness.
	it.set_process(false)
	it.set_physics_process(false)
	it._leaf_set(0.0)
	await process_frame
	var p0: Vector3 = leaf.transform * free
	print("closed: free-edge midpoint room-local (%.4f, %.4f, %.4f)  her closed (0.5000, 1.2275, -2.2155)" % [p0.x, p0.y, p0.z])
	it._leaf_set(1.0)
	await process_frame
	var p1: Vector3 = leaf.transform * free
	print("open:   free-edge midpoint room-local (%.4f, %.4f, %.4f)  her open   (-0.4625, 1.2275, -1.1780)" % [p1.x, p1.y, p1.z])
	var dx := absf(p1.x - (-0.4625)); var dz := absf(p1.z - (-1.1780))
	print("RESULT delta x %.5f z %.5f -> %s" % [dx, dz, "MATCHES HER NUMBER" if dx < 0.001 and dz < 0.001 else "DOES NOT MATCH"])
	# and the sweep: the free edge must not pass through the frame, so report its x extent through the swing
	var lo := 99.0; var hi := -99.0
	for k in 19:
		it._leaf_set(float(k) / 18.0)
		var pk: Vector3 = leaf.transform * free
		lo = minf(lo, pk.x); hi = maxf(hi, pk.x)
	print("sweep: free-edge midpoint x runs %.4f..%.4f over 0..90 deg" % [lo, hi])
	quit(0)
