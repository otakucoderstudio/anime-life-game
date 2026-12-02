extends SceneTree
# font size + wallpaper from an image file. env OUT prefix
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open()
	var img := Image.create(640, 1280, false, Image.FORMAT_RGB8)
	for y in 1280: for x in 640: img.set_pixel(x, y, Color(0.9 - y / 1800.0, 0.35 + x / 1500.0, 0.55 + y / 2600.0))
	img.save_png("/tmp/wp_test.png")
	var W = load("res://ui/phone_apps/wallpaper.gd")
	h.open_app("settings"); for i in 10: await process_frame
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "before.png")
	var f0: float = h._fs
	h._fs = 1.3; W.save_cfg(h); h._layout(); h.open_app("settings")
	var ok: bool = W.choose(h, "/tmp/wp_test.png")
	for i in 12: await process_frame
	print("PS wallpaper ", W.has_wall(), " fs ", h._fs)
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "after.png")
	h._wp_browse = "/tmp"; h.open_app("settings"); for i in 10: await process_frame
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "browse.png")
	h._wp_browse = ""; W.reset(h); h._fs = 1.0; W.save_cfg(h)
	print("PS reset ", not W.has_wall())
	print("PS ", "PASS" if ok and not W.has_wall() and f0 == 1.0 else "FAIL")
	quit()
