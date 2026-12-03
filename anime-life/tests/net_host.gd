extends SceneTree
# LAN host side: create the server, then print the peers and the avatar position it receives from the client.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var net = root.find_child("NetPlay", true, false)
	m.player.teleport(Vector3(-560, 0.3, -150))
	net.host()
	print("NET host: ", net.status())
	for i in 22:
		await create_timer(1.0).timeout
		var s := "NET host t=%d peers=%d avatars=%d" % [i + 1, net.multiplayer.get_peers().size(), net.avatars.size()]
		for id in net.avatars: s += " remote%s=%s" % [id, str(net.avatars[id].global_position)]
		print(s)
	print("NET host done")
	quit()
