extends SceneTree
# the phone app must compile and draw: open the multiplayer panel on the phone and count what it built
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var ph = root.find_child("PhoneHost", true, false)
	if ph == null: print("NETUI no phone host"); quit(); return
	ph.open(); ph.open_app("net")
	for i in 4: await process_frame
	print("NETUI app=", ph._app, " children=", ph.content.get_child_count())
	var net = root.find_child("NetPlay", true, false)
	net.host()
	for i in 4: await process_frame
	ph.open_app("net")
	print("NETUI hosted status=", net.status(), " children=", ph.content.get_child_count())
	net.leave()
	print("NETUI left status=", net.status())
	quit()
