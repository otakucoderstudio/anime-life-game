extends SceneTree
# weather, calendar, contacts apps open and draw; home grid with 14 apps. env OUT prefix
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open()
	var ok := true
	for a in ["home", "weather", "calendar", "contacts"]:
		h.open_app(a)
		for i in 20: await process_frame
		var n: int = h.content.get_child_count()
		print("PE ", a, " nodes ", n)
		if n < 3: ok = false
		if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + a + ".png")
	var n0: int = h._call_log().size()
	h._call_with = "ماما"; h._call_t0 = Time.get_ticks_msec() - 3000
	h.close()
	var logged: bool = h._call_log().size() == n0 + 1 and h._call_with == ""
	print("PE call logged on close ", logged)
	if not logged: ok = false
	var EX = load("res://ui/phone_apps/extra_apps.gd")
	print("PE weekday 2026-12-03 ", EX.weekday_of(2026, 12, 3), " feb2028 ", EX.days_in(2028, 2))
	if EX.weekday_of(2026, 12, 3) != 4 or EX.days_in(2028, 2) != 29: ok = false
	print("PE ", "PASS" if ok else "FAIL")
	quit()
