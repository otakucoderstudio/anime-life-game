extends SceneTree
# phone Gallery, Calls, Music apps. env OUT (prefix)
func _initialize():
	DirAccess.remove_absolute("user://calls.json")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open()
	h.open_app("camera"); for i in 2: await process_frame
	await h.take_photo(); await h.take_photo()
	for i in 3: await process_frame
	h.open_app("gallery"); for i in 4: await process_frame
	var np: int = h.photo_files().size()
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "_gallery.png")
	h._gal_view = h.photo_files()[0]; h.open_app("gallery"); for i in 2: await process_frame
	h._call_with = "ماما"; h._call_t0 = Time.get_ticks_msec() - 65000; h.open_app("calls")
	for i in 20: await process_frame
	h._tick()
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "_call.png")
	var ct: float = h._call_t
	h.end_call(); for i in 2: await process_frame
	var lg: Array = h._call_log()
	h.open_app("music"); for i in 2: await process_frame
	print("P2 photos ", np, " call ", ct, " log ", lg.size(), " tracks ", h.music_tracks().size())
	print("P2 ", "PASS" if np >= 2 and ct >= 65.0 and lg.size() == 1 else "FAIL")
	quit()
