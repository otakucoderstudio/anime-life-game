extends SceneTree
# Light pass bench: one fixed camera pair and a frame time, so every step of the light and air pass is measured
# against the same picture and the same street. AL_SHOT names the output prefix.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var Q = root.get_node("Quality")
	var sun: DirectionalLight3D = m.sun
	var env: Environment = m.env
	print("LB tier=%d (%s) sun_shadow=%s mode=%d max_dist=%.0f atlas=%d blur=%.1f fog=%s dens=%.5f fogcol=%s bg=%s" % [
		Q.tier, Q.cfg().get("name", "?"), str(sun.shadow_enabled), sun.directional_shadow_mode,
		sun.directional_shadow_max_distance, int(Q.cfg().get("shadow_size", 2048)), sun.shadow_blur,
		str(env.fog_enabled), env.fog_density, str(env.fog_light_color), str(env.background_color)])
	# caster census: who is allowed to cast
	var on := 0; var off := 0; var other := 0
	var by_owner := {}
	for g in m.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = g
		match gi.cast_shadow:
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: off += 1
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON: on += 1
			_: other += 1
		# attribute the node to its top-level owner under Main
		var n: Node = gi
		while n.get_parent() != null and n.get_parent() != m:
			n = n.get_parent()
		var k := n.name
		if not by_owner.has(k): by_owner[k] = [0, 0]
		if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: by_owner[k][1] += 1
		else: by_owner[k][0] += 1
	print("LB casters on=%d off=%d other=%d" % [on, off, other])
	var keys := by_owner.keys()
	keys.sort_custom(func(a, b): return by_owner[a][0] + by_owner[a][1] > by_owner[b][0] + by_owner[b][1])
	for i in mini(14, keys.size()):
		var k: String = keys[i]
		print("LB   %-22s on=%d off=%d" % [k, by_owner[k][0], by_owner[k][1]])
	# fixed view
	# hide every 2D overlay so the eye is on the light, not the HUD
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in m.find_children("*", "CanvasItem", true, false):
		ci.visible = false
	for nm in ["Traffic", "Bus", "CarDrive", "Train", "TrainNorth"]:
		var n2 = m.get_node_or_null(nm)
		if n2 != null: n2.visible = true     # traffic ON: the frame time is the street's real load
	m.player.set_third_person(true)
	m.player.set_physics_process(false); m.player.set_process(false)
	m.player.teleport(Vector3(0, 0.1, -70)); m.player.yaw = 0.0; m.player.pitch = 0.0
	m.player.body.rotation.y = 0.0
	for i in 20: await process_frame
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true
	var pivot: Vector3 = m.player.global_position + Vector3(0, m.player.TP_HEAD, 0)
	# shot 1: the same third-person view the character check used
	cam.global_position = pivot + Vector3(m.player.TP_SHOULDER, 0.0, 3.0)
	cam.global_rotation = Vector3(0, 0, 0)
	await process_frame; await process_frame
	var pre := OS.get_environment("AL_SHOT")
	if pre == "": pre = "light"
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/%s_street.png" % pre)
	print("LB shot %s_street" % pre)
	# shot 2: long view down the street, for depth and the horizon
	cam.global_position = pivot + Vector3(0.0, 2.0, 9.0)
	cam.look_at(pivot + Vector3(0, 1.2, -70), Vector3.UP)
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/%s_far.png" % pre)
	print("LB shot %s_far" % pre)
	# frame time at the street camera, vsync off, traffic on
	cam.global_position = pivot + Vector3(m.player.TP_SHOULDER, 0.0, 3.0)
	cam.global_rotation = Vector3(0, 0, 0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 20: await process_frame
	var t0 := Time.get_ticks_usec()
	for i in 60: await process_frame
	var ms := float(Time.get_ticks_usec() - t0) / 60000.0
	print("LB frame_ms=%.2f" % ms)
	quit()
