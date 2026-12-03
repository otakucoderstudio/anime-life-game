extends SceneTree
# client side: joins the host, asks to be carried, prints the link once the host accepts
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var net = root.find_child("NetPlay", true, false)
	net.join("127.0.0.1")
	for i in 200: await process_frame
	net.ask(1, "carry")
	for i in 400: await process_frame
	print("GC link_with ", net.link_with, " mode ", net.link_mode, " status ", net.status())
	print("GC ", "PASS" if net.link_with == 1 and net.link_mode == "carry" else "FAIL")
	quit()
