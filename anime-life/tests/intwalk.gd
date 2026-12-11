extends SceneTree
# Walks the player into a shop door and back out again, with real movement input, and reports what happened.
# This is the check for "cross a doorway and be inside": no tapping anywhere in it.
# AL_KIND shop kind (default cafe)
var m
func _initialize():
	var kind := OS.get_environment("AL_KIND") if OS.get_environment("AL_KIND") != "" else "cafe"
	var tag := OS.get_environment("AL_TAG") if OS.get_environment("AL_TAG") != "" else "walk"
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	m.get_node("DayNight").set_process(false)
	var dr := {}
	for d in m.doors:
		if String(d.kind) == kind: dr = d; break
	if dr.is_empty(): print("IW no door %s" % kind); quit(); return
	var dp := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var t = m.get_node("Touch")
	if OS.get_environment("AL_MODE") == "pass":
		# the case the direction rule exists for: walk ALONG the pavement past the door, 0.1 m off its centre line
		m.player.teleport(Vector3(dp.x - 0.1, 0.1, dp.z + 4.0)); m.player.yaw = 0.0
		for i in 25: await process_frame
		t.move = Vector2(0, -1)
		var fp := 0
		var closest := 99.0
		while fp < 120:
			await process_frame
			fp += 1
			closest = minf(closest, Vector2(m.player.global_position.x - dp.x, m.player.global_position.z - dp.z).length())
		t.move = Vector2.ZERO
		print("IW pass-by: inside='%s' closest=%.2f m ended=%.2f,%.2f" % [m.inside_kind, closest, m.player.global_position.x, m.player.global_position.z])
		quit(); return
	# stand 2.2 m out in front of the door, facing it (+X for a door on the west-facing shop row)
	m.player.teleport(Vector3(dp.x - 2.2, 0.1, dp.z)); m.player.yaw = -PI / 2.0
	for i in 25: await process_frame
	print("IW start player=%.2f,%.2f prompt=%s '%s' inside='%s'" % [m.player.global_position.x, m.player.global_position.z, str(t.obtn.visible), t.obtn.text, m.inside_kind])
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/iw_%s_outside.png" % tag)
	# walk at it
	t.move = Vector2(0, -1)
	var f := 0
	while f < 240 and m.inside_kind == "":
		await process_frame
		f += 1
	print("IW walked in after %d frames: inside='%s' player=%.2f,%.2f,%.2f" % [f, m.inside_kind, m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	t.move = Vector2.ZERO
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/iw_%s_inside.png" % tag)
	# walk back out through the door: inside, the door is on the -Z wall and the player faces it (yaw PI)
	t.move = Vector2(0, 1)
	f = 0
	while f < 240 and m.inside_kind != "":
		await process_frame
		f += 1
	print("IW walked out after %d frames: inside='%s' player=%.2f,%.2f" % [f, m.inside_kind, m.player.global_position.x, m.player.global_position.z])
	t.move = Vector2.ZERO
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/iw_%s_back.png" % tag)
	print("IW dist_to_door=%.2f" % Vector2(m.player.global_position.x - dp.x, m.player.global_position.z - dp.z).length())
	quit()
