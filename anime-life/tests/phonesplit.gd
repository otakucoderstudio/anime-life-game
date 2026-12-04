extends SceneTree
# The clock, calculator and notes apps after the split into ui/phone_apps/basic_apps.gd: each opens and draws.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var ph = root.find_child("PhoneHost", true, false)
	if ph == null:
		for n in m.find_children("*", "CanvasLayer", true, false):
			if n.has_method("open_app"): ph = n
	print("PS host ", ph != null)
	ph.open()
	for i in 6: await process_frame
	print("PS content ", ph.content != null)
	var ok := true
	for a in ["clock", "calc", "notes"]:
		ph.open_app(a)
		for i in 4: await process_frame
		var n: int = ph.content.get_child_count()
		print("PS app ", a, " children ", n)
		if n < 2: ok = false
	ph.open_app("clock")
	for i in 4: await process_frame
	# the stopwatch start button flips _sw_run through the module's closure
	var before: bool = ph._sw_run
	for c in ph.content.get_children():
		if c is Button and String(c.text) == "ابدأ":
			c.pressed.emit(); break
	for i in 2: await process_frame
	print("PS stopwatch ", before, " -> ", ph._sw_run)
	if ph._sw_run == before: ok = false
	ph.open_app("calc")
	for i in 3: await process_frame
	for c in ph.content.get_children():
		if c is Button:
			if String(c.text) == "7": c.pressed.emit()
			if String(c.text) == "=": c.pressed.emit()
	for i in 2: await process_frame
	print("PS calc text '", ph._calc_text, "'")
	if String(ph._calc_text) != "7": ok = false
	ph.open_app("notes")
	for i in 3: await process_frame
	print("PS notes box ", ph._notes != null)
	if ph._notes == null: ok = false
	print("PS ", "PASS" if ok else "FAIL")
	quit()
