# THE KERB, WITH THE CLIMB'S OWN STATE PRINTED. Same walk as _eastpave.gd - road to the nearest East Town door,
# pressing forward - but every sample also reports whether the climb armed and whether it is stuck climbing.
# CAN A BODY GET FROM THE ROAD ONTO THE RAISED PAVEMENT AND THROUGH A DOOR. Straight line from the carriageway to the nearest
# East Town door, pressing forward the whole way; prints the feet height as it goes so a refusal at the kerb is visible.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	var best := {}; var bd := 1e9
	for d in m.doors:
		if not String(d.get("kind", "")).begins_with("et_"): continue
		var dp := Vector3(float(d.p[0]), 0.0, float(d.p[2]))
		var dd: float = absf(dp.z + 96.0) + absf(dp.x - 255.0)
		if dd < bd: bd = dd; best = d
	var door := Vector3(float(best.p[0]), 0.0, float(best.p[2]))
	print("KERB door kind=%s at (%.2f, %.2f)" % [String(best.kind), door.x, door.z])
	p.teleport(Vector3(255.0, 0.1, -95.6))
	var _dx: float = door.x - 255.0
	var _dz: float = door.z + 95.6
	p.yaw = atan2(-_dx, -_dz)
	for i: int in 6: await process_frame
	print("KERB start (%.2f, %.3f, %.2f) yaw=%.3f" % [p.global_position.x, p.global_position.y, p.global_position.z, p.yaw])
	Input.action_press("ui_up")
	var maxy := -9.0
	for i: int in 240:
		await physics_frame
		maxy = maxf(maxy, p.global_position.y)
		if i % 40 == 0:
			print("KERB f%d at (%.2f, %.3f, %.2f) lifts=%d arms=%d climbing=%s ticks=%d rise=%.4f inside='%s'" % [i, p.global_position.x, p.global_position.y, p.global_position.z, p._lifts, p._climb_arms, str(p._climbing), p._climb_ticks, p._climb_rise, m.inside_kind])
		if m.inside_kind != "":
			print("KERB ENTERED '%s' after %d frames, lifts=%d, top y=%.3f" % [m.inside_kind, i, p._lifts, maxy])
			Input.action_release("ui_up"); quit(0); return
	Input.action_release("ui_up")
	print("KERB NOT entered: body (%.2f, %.3f, %.2f) lifts=%d top y=%.3f door (%.2f, %.2f)" % [p.global_position.x, p.global_position.y, p.global_position.z, p._lifts, maxy, door.x, door.z])
	quit(0)
