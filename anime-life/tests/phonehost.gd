extends SceneTree
# Opens the phone host and saves each look x screen. Env VP=WxH sets the viewport (default 1280x720).
func _initialize():
	var vp := OS.get_environment("VP")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var h = m.get_node("PhoneHost")
	h.open()
	var n: int = h._looks.size() + 1
	for k in n:
		h._li = k - 1
		for sname in ["lock_screen", "app_chat", "app_map"]:
			h._show(sname)
			for i in 3: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/downloads/ph_%s_%s_%s.png" % [vp, h.look_name(), sname])
	# overlap check: art rect vs side columns
	var ar: Rect2 = Rect2(h.art.position, h.art.size)
	for b in h._btns.values():
		if (b as Control).visible and Rect2((b as Control).position, (b as Control).size).intersects(ar): print("OVERLAP ", b.text, " ", ar)
	print("PHONEHOST ok looks=", n)
	quit()
