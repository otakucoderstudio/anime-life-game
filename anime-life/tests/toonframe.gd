extends SceneTree
# THE 3 m TOON APRON FRAME: one walker, camera 3 m away, at the frame of the walk where the legs are furthest apart (that is
# the frame a split apron would show a gap in), toon outline on as the High tier ships it, plus what that camera costs.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 30: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null or ped.peds.is_empty(): print("TOON no pedestrians"); quit(); return
	var p: Dictionary = ped.peds[0]
	var body: Node3D = p.node
	var pl = m.player
	pl.set_process(false); pl.set_physics_process(false)
	ped.set_physics_process(false)
	body.global_position = Vector3(30.0, 0.0, -6.0)   # open park ground, nothing to walk behind
	for i in 10: await process_frame
	var ap: AnimationPlayer = body.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = body.find_child("Skeleton3D", true, false)
	print("TOON clips=%s outline=%s" % [str(ap.get_animation_list()), "see tier"])
	ap.play("walk")
	ap.pause()
	var len_s: float = ap.get_animation("walk").length
	# ankle separation across the cycle: the widest is the worst frame for a split apron
	var feet := []
	for i in sk.get_bone_count():
		var nm := String(sk.get_bone_name(i)).to_lower()
		if nm.contains("foot") or nm.contains("ankle") or nm.contains("toe"): feet.append(i)
	var best_t := 0.0; var best_d := -1.0
	for k in 32:
		var t := len_s * float(k) / 32.0
		ap.seek(t, true)
		await process_frame
		if feet.size() >= 2:
			var a: Vector3 = sk.global_transform * sk.get_bone_global_pose(feet[0]).origin
			var b: Vector3 = sk.global_transform * sk.get_bone_global_pose(feet[1]).origin
			var d := a.distance_to(b)
			if d > best_d: best_d = d; best_t = t
	ap.seek(best_t, true)
	await process_frame
	print("TOON worst_frame t=%.3f of %.3f ankle_sep=%.3f m feet=%d" % [best_t, len_s, best_d, feet.size()])
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 60.0
	var chest: Vector3 = body.global_position + Vector3(0.0, 1.05, 0.0)
	var dir := Vector3(1, 0, 0.35).normalized()
	pl.global_position = body.global_position + dir * 3.0
	cam.global_position = chest + dir * 3.0
	cam.look_at(chest, Vector3.UP)
	cam.current = true
	for i in 15: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/scratch_png/toon_apron_3m.png")
	var t0 := Time.get_ticks_usec(); var n := 0; var worst := 0; var last := t0
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < 3.0:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last); last = now
		n += 1
	var el := float(Time.get_ticks_usec() - t0) / 1000000.0
	print("TOON draws=%d prims=%d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	print("TOON frame fps=%.1f avg_ms=%.1f worst_ms=%.1f tier=%s res=%s" % [float(n) / el, el * 1000.0 / float(n), float(worst) / 1000.0, str(OS.get_environment("AL_TIER")), str(root.get_viewport().get_visible_rect().size)])
	quit()
