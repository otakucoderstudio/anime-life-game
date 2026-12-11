extends SceneTree
# carry UI: a request from a friend must appear in the open panel by itself, and the home tile marks it
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var ph = root.find_child("PhoneHost", true, false)
	net.on = true; net.role = "host"
	net._spawn(2)
	ph.open(); ph.open_app("net")
	for i in 10: await process_frame
	var before: int = ph.content.get_child_count()
	# the friend asks to carry us while the panel is already open
	net.req_in = {"from": 2, "mode": "carry"}
	var t0 := Time.get_ticks_msec()
	var seen := false
	while Time.get_ticks_msec() - t0 < 3000:
		await process_frame
		var labels: Array = []
		var stack: Array = [ph.content]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
				if c is Label and (c.text.contains("لاعب 2") or c.text.contains("قبول")): labels.append(c.text)
		if labels.size() > 0: seen = true; break
	print("NCUI panel redrawn ", seen, " children ", before, " -> ", ph.content.get_child_count())
	# the home tile carries the marker while a request waits
	net.req_in = {"from": 2, "mode": "carry"}
	ph.open_app("home")
	for i in 6: await process_frame
	var home_txt := ""
	var st2: Array = [ph.content]
	while not st2.is_empty():
		var n2: Node = st2.pop_back()
		for c in n2.get_children():
			st2.append(c)
			if c is Label and c.text.contains("طلب"): home_txt = c.text
	print("NCUI home marker '", home_txt, "'")
	net.req_in = {}
	ph.open_app("home")
	for i in 6: await process_frame
	var clean := true
	var st3: Array = [ph.content]
	while not st3.is_empty():
		var n3: Node = st3.pop_back()
		for c in n3.get_children():
			st3.append(c)
			if c is Label and c.text.contains("(طلب)"): clean = false
	print("NCUI home clean ", clean)
	print("NCUI ", "PASS" if seen and home_txt != "" and clean else "FAIL")
	quit()
