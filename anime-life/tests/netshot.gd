extends SceneTree
# phone screenshot of the multiplayer app, idle and hosted
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var ph = root.find_child("PhoneHost", true, false)
	ph.open(); ph.open_app("net")
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/net_idle.png")
	var net = root.find_child("NetPlay", true, false)
	net.host()
	for i in 4: await process_frame
	ph.open_app("net")
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/net_host.png")
	net.leave()
	quit()
