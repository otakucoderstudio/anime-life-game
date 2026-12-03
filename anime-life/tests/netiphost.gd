extends SceneTree
# host panel: after استضافة the phone shows the address a friend types. env OUT render.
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
	net.host(); for i in 4: await process_frame
	h.open_app("net"); for i in 8: await process_frame
	var labels: Array = []; _find(h.content, "Label", labels)
	var big := ""
	var all := ""
	for l in labels:
		all += l.text + " | "
		if l.get_theme_font_size("font_size") >= 26 and l.text.contains("."): big = l.text
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	print("NETHOST ips ", net.local_ips(), " top ", net.host_ip(), " big ", big, " role ", net.role)
	print("NETHOST ", "PASS" if big == net.host_ip() and big.contains(".") and all.contains("عنوان الاستضافة") else "FAIL")
	net.leave()
	quit()
