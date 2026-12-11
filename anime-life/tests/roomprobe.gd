extends SceneTree
# ONE ROOM, ONE CAMERA, TWO HOURS. What an interior looks like at 13:00 and at 23:00, and what a frame costs inside it.
# Same room, same camera, same tier, HUD hidden, player frozen, so the only difference between the two frames is the hour.
# ROOMPROBE_KIND (default cafe), ROOMPROBE_HOUR (default 13), ROOMPROBE_SECONDS (default 3), ROOMPROBE_TAG.
var m
func _initialize():
	var kind := OS.get_environment("ROOMPROBE_KIND")
	if kind == "": kind = "cafe"
	var hour := float(OS.get_environment("ROOMPROBE_HOUR"))
	if hour <= 0.0: hour = 13.0
	var secs := float(OS.get_environment("ROOMPROBE_SECONDS"))
	if secs <= 0.0: secs = 3.0
	var tag := OS.get_environment("ROOMPROBE_TAG")
	if tag == "": tag = "shot"
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	m.enter(kind, Vector3(0.0, 0.1, 0.0))
	for i in 20: await physics_frame
	if m.interior == null:
		print("ROOMPROBE no interior built for %s" % kind); quit(); return
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = hour; dn.apply()
	# the game's own path for interior light, when it exists (before the change it does not, and enter() already ran)
	if m.has_method("apply_interior_light"): m.apply_interior_light()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	m.player.pitch = 0.15
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/room_%s_%s.png" % [kind, tag])
	# what the room is lit by, and what it costs: lights, shadow casters, ambient, sun
	var lights := 0; var shadow_lights := 0; var energy := 0.0
	for n in m.interior.find_children("*", "OmniLight3D", true, false):
		lights += 1; energy += (n as OmniLight3D).light_energy
		if (n as OmniLight3D).shadow_enabled: shadow_lights += 1
	print("ROOMLIGHT kind=%s hour=%.1f lights=%d shadow_lights=%d light_energy_sum=%.2f ambient=%.3f ambient_color=%s sun=%.3f daylight=%.2f" % [
		kind, hour, lights, shadow_lights, energy, m.env.ambient_light_energy, str(m.env.ambient_light_color), m.sun.light_energy,
		float(m.daynight.get("daylight")) if m.daynight.get("daylight") != null else -1.0])
	var t0 := Time.get_ticks_usec(); var n := 0; var worst := 0; var last := t0
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < secs:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last); last = now
		n += 1
	var el := float(Time.get_ticks_usec() - t0) / 1000000.0
	print("ROOMPROBE kind=%s hour=%.1f tag=%s frames=%d seconds=%.2f fps=%.1f worst_frame_ms=%.1f" % [kind, hour, tag, n, el, float(n) / el, float(worst) / 1000.0])
	quit()
