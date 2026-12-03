extends SceneTree
# session chat: a phrase or emoji appears over the sender's head and lands in the phone log
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var ph = root.find_child("PhoneHost", true, false)
	net.on = true; net.role = "host"; net._spawn(2)
	net._me(2, "يوكي", Color(0.36, 0.75, 0.45))
	var av = net.avatars[2]
	var p = net.player
	av.global_position = p.global_position + Vector3(-sin(p.yaw), 0, -cos(p.yaw)) * 4.5 + Vector3(2.6, 0, 0)
	av.rotation.y = p.yaw + PI
	net._show_said(2, "سلام")
	for i in 6: await process_frame
	var sy = av.get_node_or_null("Say")
	print("NCH bubble ", sy != null and sy.visible, " text ", sy.text if sy != null else "-")
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	# the phone: session entry in the chat app, then the session view
	ph.open(); ph.open_app("chat")
	for i in 8: await process_frame
	var t1 := _texts(ph.content)
	var entry: bool = false
	for t in t1: if String(t).begins_with("لاعبون في الجلسة"): entry = true
	ph._th_view = "chat:net"; ph.open_app("chat")
	for i in 8: await process_frame
	var t2 := _texts(ph.content)
	var logged: bool = false; var has_emoji: bool = false; var has_phrase: bool = false
	for t in t2:
		var s := String(t)
		if s.begins_with("يوكي: سلام"): logged = true
		if s == "😀": has_emoji = true
		if s == "سلام": has_phrase = true
	if OS.get_environment("OUT2") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT2"))
	# tap the emoji: our own line is added to the log at once
	var before: int = net.chat_log.size()
	for c in ph.content.get_children():
		if c is Button and String(c.text) == "😀": c.pressed.emit(); break
	for i in 6: await process_frame
	var own: bool = net.chat_log.size() == before + 1 and String(net.chat_log[net.chat_log.size() - 1]["text"]) == "😀"
	print("NCH entry ", entry, " logged ", logged, " emoji ", has_emoji, " phrase ", has_phrase, " own ", own)
	print("NCH ", "PASS" if sy != null and sy.visible and entry and logged and has_emoji and has_phrase and own else "FAIL")
	quit()

func _texts(n: Node) -> Array:
	var out: Array = []
	var stack: Array = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		for c in x.get_children():
			stack.append(c)
			if c is Label: out.append(c.text)
			elif c is Button: out.append(c.text)
	return out
