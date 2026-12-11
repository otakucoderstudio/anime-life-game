extends SceneTree
# local play address field: tapping it opens the in-phone number pad and the pad types into the field. env OUT for a render.
func _find(n: Node, cls: String, out: Array) -> void:
	for c in n.get_children():
		if c.is_class(cls): out.append(c)
		_find(c, cls, out)

func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open()
	for i in 10: await process_frame
	h.open_app("net"); for i in 6: await process_frame
	var les: Array = []; _find(h.content, "LineEdit", les)
	if les.is_empty(): print("NETIP FAIL no field"); quit(); return
	var ip: LineEdit = les[0]
	ip.grab_focus(); for i in 3: await process_frame
	var btns: Array = []; _find(h.content, "Button", btns)
	var pad: Array = []
	for b in btns:
		if b.get_parent() != null and b.get_parent().get_child_count() >= 12: pad.append(b)
	var want := "192.168.43.1"
	for ch in want:
		for b in pad:
			if b.text == String(ch): b.pressed.emit(); break
		await process_frame
	var got: String = h._net_ip
	var les2: Array = []; _find(h.content, "LineEdit", les2)
	var shown: String = les2[0].text if not les2.is_empty() else ""
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	# the panel is rebuilt when the app reopens: the typed address must survive
	h.open_app("home"); await process_frame; h.open_app("net"); for i in 4: await process_frame
	var les3: Array = []; _find(h.content, "LineEdit", les3)
	var kept: String = les3[0].text if not les3.is_empty() else ""
	print("NETIP field ", got, " shown ", shown, " kept ", kept, " kb ", h._net_kb, " padbtns ", pad.size())
	print("NETIP ", "PASS" if got == want and shown == want and kept == want else "FAIL")
	quit()
