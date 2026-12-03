extends SceneTree
# discovery: the listener parses a host shout and the panel lists it as a tappable room; the host broadcasts once a second
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var net = root.find_child("NetPlay", true, false)
	net.scan()
	for i in 5: await process_frame
	print("ND listening ", net._lis != null)
	var tx := PacketPeerUDP.new()
	tx.set_dest_address("127.0.0.1", net.DISCOVERY_PORT)
	tx.put_packet(("ANIMELIFE|غرفة 4242|7777|2").to_utf8_buffer())
	for i in 20: await process_frame
	print("ND hosts seen ", net.hosts.size())
	for ip in net.hosts.keys(): print("ND entry ", ip, " ", net.hosts[ip]["name"], " players ", net.hosts[ip]["players"])
	var ok: bool = net.hosts.size() == 1
	# host side: a broadcast socket is up and the room name is set
	net.host()
	for i in 130: await process_frame
	print("ND host broadcasting ", net._bc != null, " room ", net.room)
	ok = ok and net._bc != null and net.room != ""
	# expiry: an entry older than six seconds drops off the list
	net.leave(); net.scan()
	for i in 5: await process_frame
	net.hosts["10.0.0.9"] = {"name": "قديمة", "port": 7777, "players": 1, "t": 0.0}
	for i in 20: await process_frame
	print("ND after expiry ", net.hosts.size())
	ok = ok and net.hosts.size() == 0
	var ph = root.find_child("PhoneHost", true, false)
	net.hosts["192.168.43.1"] = {"name": "غرفة 4242", "port": 7777, "players": 2, "t": Time.get_ticks_msec() / 1000.0}
	ph.open(); ph.open_app("net")
	for i in 8: await process_frame
	print("ND panel children ", ph.content.get_child_count())
	ok = ok and ph.content.get_child_count() > 9
	print("ND ", "PASS" if ok else "FAIL")
	quit()
