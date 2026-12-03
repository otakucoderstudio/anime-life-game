extends SceneTree
# contacts: session players are listed with their chosen name, add-friend persists, and a ring shows the incoming call screen
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var ph = root.find_child("PhoneHost", true, false)
	# clean friends file for a repeatable run
	DirAccess.remove_absolute("user://friends.json")
	net.on = true; net.role = "host"
	net._spawn(2)
	net.names[2] = "يوكي"
	ph.open(); ph.open_app("contacts")
	for i in 8: await process_frame
	var texts := _texts(ph.content)
	var listed: bool = texts.has("لاعبون في الجلسة") and texts.has("يوكي") and texts.has("إضافة")
	print("NCT list ", listed, " texts ", texts.size())
	if OS.get_environment("OUT2") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT2"))
	# add as friend: the button writes it and the row switches to صديق
	net.add_friend("يوكي")
	ph.open_app("contacts")
	for i in 6: await process_frame
	var texts2 := _texts(ph.content)
	var added: bool = texts2.has("صديق ✓") and net.is_friend("يوكي")
	print("NCT added ", added, " friends ", net.friends())
	# a ring: the phone opens the call screen by itself and offers accept / refuse
	net.call_req = 2
	for i in 10: await process_frame
	var texts3 := _texts(ph.content)
	var rang: bool = ph._app == "calls" and texts3.has("مكالمة واردة") and texts3.has("قبول") and texts3.has("يوكي")
	print("NCT ring app ", ph._app, " incoming ", rang)
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	net.call_req = 0
	print("NCT ", "PASS" if listed and added and rang else "FAIL")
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
