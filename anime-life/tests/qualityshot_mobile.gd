extends SceneTree
# same view at every Quality tier. env OUT prefix -> OUT<tier>.png. Prints msaa/glow/tonemap/shadow settings per tier (desktop software render)
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	m.get_node("Player").teleport(Vector3(3, 0.2, 30)) if m.has_node("Player") else null
	var Q = root.get_node("Quality")
	Q.manual = true   # this pass sets every tier itself; the frame-rate fallback must not move it
	for t in 4:
		Q.set_tier(t)
		for i in 12: await process_frame
		print("QS tier ", t, " ", Q.cfg().name, " msaa ", root.msaa_3d, " glow ", m.env.glow_enabled, " tone ", m.env.tonemap_mode, " shadowdist ", m.sun.directional_shadow_max_distance, " splits ", m.sun.directional_shadow_mode)
		if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + str(t) + ".png")
	print("QM method ", ("rd" if RenderingServer.get_rendering_device() != null else "gl"), " ssao ", m.env.ssao_enabled, " glow ", m.env.glow_enabled)
	var ok: bool = true
	Q.set_tier(1)
	for i in 3: await process_frame
	ok = ok and root.msaa_3d == Viewport.MSAA_DISABLED
	print("QS ", "PASS" if ok else "FAIL")
	quit()
