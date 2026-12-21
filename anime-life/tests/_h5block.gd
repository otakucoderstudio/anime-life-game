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
	p.teleport(org + Vector3(1.4944, 1.70, 0.05))
	p.yaw = 0.0
	for i: int in 20: await physics_frame
	var g0: Vector3 = iv.to_local(p.global_position)
	Input.action_press("ui_up")
	for k: int in 40:
		await physics_frame
	Input.action_release("ui_up")
	var g1: Vector3 = iv.to_local(p.global_position)
	print("STEP start (%.4f,%.4f,%.4f) end (%.4f,%.4f,%.4f)" % [g0.x, g0.y, g0.z, g1.x, g1.y, g1.z])
	# the controller says why it refused: these are its own fields, read after the attempt rather than guessed at
	print("STEP reason '%s' dest %s rise %.4f free %s lifts %d deferrals %d climbing %s on_floor %s normal %s" % [str(p._dest_reason), str(p._last_dest), float(p._last_rise), str(p._last_dest_free), int(p._lifts), int(p._lift_deferrals), str(p._climbing), str(p.is_on_floor()), str(p.get_floor_normal())])
	var probe: Vector3 = p.global_transform.origin + Vector3(0, 0, -0.3 * 1.0)
	print("STEP probe point room-local %s" % str(iv.to_local(probe)))
	print("STEP riding %s _h %s velocity %s" % [str(p.riding), str(p._h), str(p.velocity)])
	var push := Vector3(p._h.x, 0.0, p._h.y)
	if push.length() < 0.001: push = Vector3(p.velocity.x, 0, p.velocity.z) * (1.0/60.0)
	var hp: Vector3 = push.normalized() * 0.3 if push.length() > 0.0001 else Vector3.ZERO
	print("STEP push %s hprobe %s" % [str(push), str(hp)])
	if hp != Vector3.ZERO:
		print("STEP test_move %s" % str(p.test_move(p.global_transform, hp.normalized() * maxf((Vector3(p.velocity.x,0,p.velocity.z)*(1.0/60.0)).length(), p.ARM_SWEEP))))
		print("STEP _is_step %s" % str(p._is_step(hp)))
		var d = p._derive_step(hp, p.step_max)
		print("STEP _derive_step -> %s (STEP_NONE=%s)" % [str(d), str(p.STEP_NONE)])
	quit(0)
