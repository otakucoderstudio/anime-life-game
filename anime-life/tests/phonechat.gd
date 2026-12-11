extends SceneTree
# phone Messages and Chat apps: a quick reply adds my message and the contact's answer, saved on disk. env OUT
func _initialize():
	DirAccess.remove_absolute("user://chat_messages.json"); DirAccess.remove_absolute("user://chat_chat.json")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open(); h.open_app("messages")
	for i in 3: await process_frame
	h._th_view = "messages:mama"; h.open_app("messages")
	h.reply_thread("messages", "mama", 0)
	for i in 3: await process_frame
	var d: Dictionary = h._th_load("messages")
	var n: int = d["mama"].size()
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	h._th_view = ""; h.open_app("chat"); h._th_view = "chat:class"; h.open_app("chat"); h.reply_thread("chat", "class", 1)
	var n2: int = h._th_load("chat")["class"].size()
	print("PCH ", n, " ", n2, " ", "PASS" if n == 3 and n2 == 3 else "FAIL")
	quit()
