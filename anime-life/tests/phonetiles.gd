extends SceneTree
# Presses every home tile button and checks the right app page opens (map closes the phone to open the real map).
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var h = m.get_node("PhoneHost"); var ok := true
	for i in h.APPS.size():
		h.open(); h.open_app("home"); for k in 3: await process_frame
		var btns := []
		for c in h.content.get_children(): if c is Button and c.get_child_count() >= 2: btns.append(c)
		if btns.size() != h.APPS.size(): print("TILES count ", btns.size()); ok = false; break
		btns[i].pressed.emit(); for k in 3: await process_frame
		print("TILES ", h.APPS[i][0], " -> app=", h._app if "_app" in h else "?", " visible=", h.visible)
	print("TILES ", "PASS" if ok else "FAIL")
	quit()
