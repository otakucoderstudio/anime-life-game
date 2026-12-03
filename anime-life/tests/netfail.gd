extends SceneTree
# joiner timeout: a bad address must fail with an Arabic explanation instead of spinning. env OUT render.
func _find(n: Node, cls: String, out: Array) -> void:
	for c in n.get_children():
		if c.is_class(cls): out.append(c)
		_find(c, cls, out)

func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open()
	for i in 10: await process_frame
	var net = root.find_child("NetPlay", true, false)
	net.join("10.255.255.1")
	h.open_app("net"); for i in 6: await process_frame
	var mid: String = net.status()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 11000:
		await process_frame
	var st: String = net.status(); var hn: String = net.hint()
	for i in 90: await process_frame   # let the panel's 1 s poll paint the labels
	var labels: Array = []; _find(h.content, "Label", labels)
	var shown := ""
	for l in labels:
		if l.text.contains("تعذر") or l.text.contains("تأكد من صحة العنوان"): shown += l.text + " / "
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	print("NETFAIL mid ", mid)
	print("NETFAIL status ", st, " | hint ", hn.substr(0, 40))
	print("NETFAIL panel ", shown.substr(0, 60))
	print("NETFAIL ", "PASS" if net.failed and st.contains("تعذر") and hn != "" and shown.contains("تأكد من صحة العنوان") else "FAIL")
	net.leave()
	quit()
