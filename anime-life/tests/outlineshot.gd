extends SceneTree
# street view at the current tier: env OUT -> OUT.png. Used for the outline before/after.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	m.get_node("Player").teleport(Vector3(3, 0.2, 30))
	var Q = root.get_node("Quality"); Q.manual = true; Q.set_tier(int(OS.get_environment("T")))
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + ".png")
	var rs := RenderingServer
	print("OL hull_ms=", float(m.get_node("Cel").hull_usec) / 1000.0, " hulls=", m.get_node("Cel")._hull_cache.size())
	print("OL draws=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
