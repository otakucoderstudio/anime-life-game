extends SceneTree
# Opens the phone, taps through home, clock, calculator (12+30=), notes, settings, map; saves screenshots to /downloads/ph_*.png. Env VP not needed (use xvfb size).
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var h = m.get_node("PhoneHost")
	h.open()
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/ph_home.png")
	var ok := true
	h.open_app("clock"); h._sw_run = true
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/ph_clock.png")
	print("PHONE clock text=", h._page_clock.text, " sw=", h._sw_lbl.text, " statusbar=", h.clock_lbl.text)
	h.open_app("calc")
	for k in ["1", "2", "+", "3", "0", "="]: h._calc_key(k)
	print("PHONE calc 12+30 -> ", h._calc_text); if h._calc_text != "42": ok = false
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/ph_calc.png")
	h.open_app("notes"); h._notes.text = "test"; h.open_app("settings")
	print("PHONE notes saved=", FileAccess.get_file_as_string("user://notes.txt")); if FileAccess.get_file_as_string("user://notes.txt") != "test": ok = false
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/ph_settings.png")
	var l0: String = h.look_name()
	h._li = (h._li + 1) % h._looks.size(); h._apply_look(); h._layout()
	print("PHONE look ", l0, " -> ", h.look_name())
	h.close(); print("PHONE closed visible=", h.visible, " touch visible=", h.touch.visible)
	print("PHONE ", "PASS" if ok else "FAIL")
	quit()
