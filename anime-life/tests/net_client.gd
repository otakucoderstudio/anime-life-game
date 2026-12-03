extends SceneTree
# LAN client side: join 127.0.0.1, walk a few metres, and print what the host sends back.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var net = root.find_child("NetPlay", true, false)
	m.player.teleport(Vector3(-545, 0.3, -150))
	net.join("127.0.0.1")
	print("NET client: ", net.status())
	for i in 18:
		await create_timer(1.0).timeout
		m.player.global_position += Vector3(0.6, 0, 0)
		var s := "NET client t=%d status=%s avatars=%d" % [i + 1, net.status(), net.avatars.size()]
		for id in net.avatars: s += " remote%s=%s" % [id, str(net.avatars[id].global_position)]
		print(s)
	print("NET client done")
	quit()
