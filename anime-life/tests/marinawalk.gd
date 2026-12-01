extends SceneTree
# SEA3 marina: walk from the quay over the bridge onto the pontoon, along the finger, stay on the deck (y 0.4) and reach the pontoon end; step off the end and respawn on the deck.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var p = m.player; var t = p.touch; var fails := 0
	var tag := OS.get_environment("SHOT")
	p.teleport(Vector3(272.0, 0.5, -183.0)); p.yaw = 0.0; p.pitch = 0.0
	for i in 90: await physics_frame
	print("MARINA quay y=", p.global_position.y, " pos=", p.global_position)
	if absf(p.global_position.y - 0.4) > 0.15: fails += 1
	if tag != "":
		await process_frame; root.get_viewport().get_texture().get_image().save_png("/tmp/mar_%s_quay.png" % tag)
	t.move = Vector2(0, -1)   # forward = -Z over the bridge and down the pontoon
	var ymin := 9.0; var ymax := -9.0
	for i in 600:
		await physics_frame
		ymin = minf(ymin, p.global_position.y); ymax = maxf(ymax, p.global_position.y)
		if p.global_position.z < -213.0: break
		if i == 150 and tag != "": root.get_viewport().get_texture().get_image().save_png("/tmp/mar_%s_bridge.png" % tag)
	t.move = Vector2.ZERO
	print("MARINA end pos=", p.global_position, " y range ", ymin, " ", ymax)
	if p.global_position.z > -212.0 or ymin < 0.2 or ymax > 0.7: fails += 1
	if tag != "":
		await process_frame; root.get_viewport().get_texture().get_image().save_png("/tmp/mar_%s_end.png" % tag)
	# finger: from the T at z -197 walk +X
	p.teleport(Vector3(272.0, 0.5, -197.0)); p.yaw = -PI / 2.0
	for i in 20: await physics_frame
	t.move = Vector2(0, -1)
	var xdeck := 0.0
	for i in 200:
		await physics_frame
		if absf(p.global_position.y - 0.4) < 0.2: xdeck = maxf(xdeck, p.global_position.x)
	t.move = Vector2.ZERO
	print("MARINA finger pos=", p.global_position, " furthest x on the deck=", xdeck)
	if xdeck < 276.0: fails += 1   # walked out along the finger on the deck (then off its end into the shallows)
	# no wall across the pontoon: the invisible sea wall must not stop the walk at z -197 (checked above by reaching z -213)
	# step off the pontoon end: land on the sea floor (wading), no fall
	p.teleport(Vector3(272.0, 0.5, -213.0)); p.yaw = 0.0
	for i in 20: await physics_frame
	t.move = Vector2(0, -1); for i in 200: await physics_frame
	t.move = Vector2.ZERO
	for i in 300: await physics_frame
	print("MARINA after fall pos=", p.global_position)
	if p.global_position.y < -1.5 or p.global_position.y > -0.8: fails += 1   # the sea floor holds the player at wading depth (top -1.2), no 30 m fall
	print("MARINA DONE fails=", fails)
	quit()
