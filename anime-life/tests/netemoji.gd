extends SceneTree
# coloured emoji: Hotaru's PNGs are the chat buttons, and a sent emoji shows as a picture over the head
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var ph = root.find_child("PhoneHost", true, false)
	var n: int = net.emoji_tex.size()
	print("EMJ textures ", n)
	net.on = true; net.role = "host"; net._spawn(2); net._me(2, "يوكي", Color(0.36, 0.75, 0.45))
	var av = net.avatars[2]
	var p = net.player
	av.global_position = p.global_position + Vector3(-sin(p.yaw), 0, -cos(p.yaw)) * 4.5 + Vector3(2.2, 0, 0)
	av.rotation.y = p.yaw + PI
	net._show_said(2, net.EMOJI_MARK + "heart")
	for i in 8: await process_frame
	var im = av.get_node_or_null("SayImg")
	var lb = av.get_node_or_null("Say")
	print("EMJ head picture ", im != null and im.visible, " texture ", im.texture != null if im != null else false, " text hidden ", not lb.visible)
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	ph.open(); ph._th_view = "chat:net"; ph.open_app("chat")
	for i in 10: await process_frame
	var icons := 0; var pics := 0
	for c in ph.content.get_children():
		if c is Button and c.icon != null: icons += 1
		if c is TextureRect: pics += 1
	print("EMJ buttons with icon ", icons, " pictures in log ", pics)
	if OS.get_environment("OUT2") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT2"))
	var ok: bool = n == 7 and im != null and im.visible and icons == 7 and pics >= 1
	print("EMJ ", "PASS" if ok else "FAIL")
	quit()
