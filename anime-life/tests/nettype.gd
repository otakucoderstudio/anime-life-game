extends SceneTree
# free typing: the on-screen Arabic keyboard builds a message and إرسال sends it into the session chat
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var ph = root.find_child("PhoneHost", true, false)
	net.on = true; net.role = "host"; net._spawn(2)
	ph.open(); ph._th_view = "chat:net"; ph.open_app("chat")
	for i in 8: await process_frame
	var opened: bool = false
	for c in ph.content.get_children():
		if c is Button and String(c.text) == "كتابة حرة": c.pressed.emit(); opened = true; break
	for i in 8: await process_frame
	print("NTY opened ", opened, " view ", ph._th_view)
	# type سلام on the phone's own keys
	for k in ["س", "ل", "ا", "م"]:
		var hit: bool = false
		for c in ph.content.get_children():
			if c is Button and String(c.text) == k: c.pressed.emit(); hit = true; break
		if not hit: print("NTY missing key ", k)
	for i in 6: await process_frame
	print("NTY typed '", ph._say_txt, "'")
	print("NTY cw ", ph.content.size.x, " u ", ph._u)
	var xs: Array = []
	for c in ph.content.get_children():
		if c is Button: xs.append([String(c.text), c.position.x, c.size.x])
	xs.sort_custom(func(a, b): return a[1] < b[1])
	print("NTY leftmost ", xs[0], " rightmost ", xs[xs.size() - 1])
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	var before: int = net.chat_log.size()
	for c in ph.content.get_children():
		if c is Button and String(c.text) == "إرسال": c.pressed.emit(); break
	for i in 6: await process_frame
	var last: String = String(net.chat_log[net.chat_log.size() - 1]["text"]) if net.chat_log.size() > before else ""
	print("NTY sent '", last, "' view ", ph._th_view, " cleared ", ph._say_txt == "")
	print("NTY ", "PASS" if opened and last == "سلام" and ph._say_txt == "" and ph._th_view == "chat:net" else "FAIL")
	quit()
