# WHAT STOPS THE BODY AT THE TOP OF H5'S FIRST FLIGHT. The route walk reached 21 of 475 samples and stopped at
# (1.4941, 1.6247, 0.0986) - the top tread of lfA - with the landing one 0.195 riser above and 0.41 further on. This
# stands the body there and casts rays forward at four heights, so the blocker is named by a triangle and a normal
# instead of being guessed from the record's nearest_solid column.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_h5block.gd
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_5_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	if m.interior == null:
		print("BLOCK interior never built"); quit(1); return
	var p = m.player
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	p.teleport(org + Vector3(1.4944, 1.70, 0.00))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	var g: Vector3 = iv.to_local(p.global_position)
	print("WHY settled at (%.4f,%.4f,%.4f)" % [g.x, g.y, g.z])
	# 1. how far forward can the body be swept before something stops it
	for sw in [0.005, 0.01, 0.02, 0.04, 0.08, 0.12, 0.16, 0.20]:
		var blocked: bool = p.test_move(p.global_transform, Vector3(0, 0, -1) * sw)
		print("WHY test_move sweep %.3f -> %s" % [sw, "BLOCKED" if blocked else "free"])
	# 2. what is actually in front of it, at heights a capsule occupies
	var space: PhysicsDirectSpaceState3D = (m as Node3D).get_world_3d().direct_space_state
	var c: Vector3 = p.global_position + Vector3(0, 0.2679, 0)
	for h in [0.00, 0.05, 0.10, 0.20, 0.30, 0.50, 0.80, 1.20]:
		var from: Vector3 = c + Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, -0.9))
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			print("WHY ray at sphere-centre +%.2f: nothing within 0.9 m" % h)
		else:
			var lp: Vector3 = iv.to_local(hit.position)
			print("WHY ray at sphere-centre +%.2f: hit (%.4f,%.4f,%.4f) dist %.4f normal %s" % [h, lp.x, lp.y, lp.z, from.distance_to(hit.position), str(hit.normal)])
	# 3. the controller's own state while pushing
	Input.action_press("ui_up")
	for k: int in 10: await physics_frame
	print("WHY while pushing: _h %s velocity %s reason '%s' lifts %d deferrals %d climbing %s" % [str(p._h), str(p.velocity), str(p._dest_reason), int(p._lifts), int(p._lift_deferrals), str(p._climbing)])
	Input.action_release("ui_up")
	quit(0)
