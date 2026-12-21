# WALK FROM THE DISTRICT INTO THE EAST TOWN, on foot, on the shipping scene. Phase 1 walks east along the lane from the district
# side; phase 2 turns at the nearest East Town door and walks in. Headless, so the physics is the only cost.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	var best := {}
	var bd := 1e9
	for d in m.doors:
		if not String(d.get("kind", "")).begins_with("et_"): continue
		var dp := Vector3(float(d.p[0]), 0.0, float(d.p[2]))
		var dd: float = absf(dp.z + 96.0) + maxf(0.0, 246.0 - dp.x)
		if dd < bd: bd = dd; best = d
	if best.is_empty(): print("EASTDOOR no et door"); quit(1); return
	var door := Vector3(float(best.p[0]), 0.0, float(best.p[2]))
	print("EASTDOOR target kind=%s door=(%.2f, %.2f)" % [String(best.kind), door.x, door.z])
	# phase 1: from the district side, walking east along the lane at the door's z
	var lane_z := -96.0   # the open band across the frontage is z -99..-93; the door sits at its edge
	var start := Vector3(236.0, 0.1, lane_z)
	p.teleport(start); p.yaw = atan2(-1.0, 0.0)   # facing +x
	for i: int in 6: await process_frame
	print("EASTDOOR start (%.2f, %.2f) inside='%s'" % [p.global_position.x, p.global_position.z, m.inside_kind])
	Input.action_press("ui_up")
	var f := 0
	while f < 320 and p.global_position.x < 250.0:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	print("EASTDOOR after %d frames of walking east: (%.2f, %.2f)" % [f, p.global_position.x, p.global_position.z])
	# phase 2: face the door and walk in
	var to_door: Vector3 = door - p.global_position
	p.yaw = atan2(-to_door.x, -to_door.z)
	for i: int in 4: await process_frame
	Input.action_press("ui_up")
	var g := 0
	while g < 200 and m.interior == null:
		await physics_frame
		g += 1
	Input.action_release("ui_up")
	if m.interior == null:
		print("EASTDOOR NOT entered: body at (%.2f, %.2f) after %d frames, door at (%.2f, %.2f)" % [p.global_position.x, p.global_position.z, g, door.x, door.z])
	else:
		print("EASTDOOR ENTERED after %d frames: inside_kind='%s' room=%s" % [g, m.inside_kind, String(m.interior.name)])
	quit(0)
