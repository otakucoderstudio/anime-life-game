extends SceneTree
# host side of the grab handshake: waits for the client's request, accepts it, prints the link
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var net = root.find_child("NetPlay", true, false)
	net.host()
	var got := false
	for i in 400:
		await process_frame
		if not net.req_in.is_empty() and not got:
			got = true
			print("GH request from ", net.req_in["from"], " mode ", net.req_in["mode"])
			net.answer(true)
	for i in 20: await process_frame
	print("GH link_with ", net.link_with, " mode ", net.link_mode)
	print("GH ", "PASS" if got and net.link_with != 0 else "FAIL")
	quit()
