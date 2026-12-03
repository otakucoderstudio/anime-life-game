extends SceneTree
# phone screenshot of the grab / carry rows and of an incoming request
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var net = root.find_child("NetPlay", true, false)
	net.on = true; net.role = "host"; net.msg = "أنت المضيف على المنفذ 7777"
	for id in [7, 9]: net.avatars[id] = Node3D.new()
	var ph = root.find_child("PhoneHost", true, false)
	ph.open(); ph.open_app("net")
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/netgrab_rows.png")
	net.req_in = {"from": 7, "mode": "carry"}
	ph.open_app("net")
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/netgrab_ask.png")
	net.req_in = {}
	net.link_with = 7; net.link_mode = "carry"
	ph.open_app("net")
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/netgrab_linked.png")
	quit()
