extends SceneTree
# shared emotes: a wave and a dance play on the avatar and the other phone sees the same thing
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var ph = root.find_child("PhoneHost", true, false)
	net.on = true; net.role = "host"; net._spawn(2)
	net._me(2, "يوكي", Color(0.36, 0.75, 0.45))
	var av = net.avatars[2]
	var body = av.get_node("Body")
	var p = net.player
	av.global_position = p.global_position + Vector3(-sin(p.yaw), 0, -cos(p.yaw)) * 4.5 + Vector3(2.2, 0, 0)
	av.rotation.y = p.yaw + PI
	# the friend waves
	net._show_emote(2, "wave")
	for i in 8: await process_frame
	var lean: float = body.rotation.z
	var bubble = av.get_node_or_null("Say")
	print("EMT wave lean ", snappedf(lean, 0.01), " active ", net.emotes.has(2), " bubble ", bubble.visible, " ", bubble.text)
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	# dance: the body hops instead of leaning
	net._show_emote(2, "dance")
	for i in 8: await process_frame
	print("EMT dance y ", snappedf(body.position.y, 0.01), " lean back ", snappedf(body.rotation.z, 0.01))
	# the phone buttons send the same emotes
	ph.open(); ph._th_view = "chat:net"; ph.open_app("chat")
	for i in 8: await process_frame
	var found := 0
	for c in ph.content.get_children():
		if c is Button and String(c.text) in ["تلويح", "رقص"]: found += 1
	print("EMT buttons ", found)
	# the timer runs out and the body goes back to rest
	net.emotes[2][1] = 0.05
	for i in 12: await process_frame
	print("EMT rest y ", snappedf(body.position.y, 0.01), " lean ", snappedf(body.rotation.z, 0.01), " cleared ", not net.emotes.has(2))
	var ok: bool = absf(lean) > 0.001 and found == 2 and absf(body.rotation.z) < 0.001 and absf(body.position.y - 0.85) < 0.01 and not net.emotes.has(2)
	print("EMT ", "PASS" if ok else "FAIL")
	quit()
