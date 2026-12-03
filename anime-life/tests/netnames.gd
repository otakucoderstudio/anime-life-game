extends SceneTree
# names over players + character colour pick: the plate shows the chosen name, the capsule the chosen colour,
# and the choice is kept on the phone
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var ph = root.find_child("PhoneHost", true, false)
	DirAccess.remove_absolute("user://profile.json")
	net.on = true; net.role = "host"
	net._spawn(2)
	var av = net.avatars[2]
	var plate = av.get_node_or_null("Name")
	print("NNT before plate ", plate.text if plate != null else "MISSING")
	# the other phone announces its name and colour
	net._me(2, "يوكي", Color(0.36, 0.75, 0.45))
	print("NNT after plate ", plate.text, " col ", (av.get_node("Body").material_override as StandardMaterial3D).albedo_color)
	# stand the avatar in front of the player so the plate is visible in a screenshot
	var p = net.player
	av.global_position = p.global_position + Vector3(-sin(p.yaw), 0, -cos(p.yaw)) * 4.5
	av.rotation.y = p.yaw + PI
	for i in 10: await process_frame
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	# colour pick: the choice is saved and reloaded
	net.set_colour(net.PALETTE[2])
	var saved: bool = FileAccess.get_file_as_string("user://profile.json").contains(net.PALETTE[2].to_html(false))
	net.my_col = Color.WHITE; net._load_profile()
	var reloaded: bool = net.my_col.to_html(false) == net.PALETTE[2].to_html(false)
	# the panel shows the swatch row with a tick on the chosen colour
	ph.open(); ph.open_app("net")
	for i in 8: await process_frame
	var texts := _texts(ph.content)
	var row: bool = texts.has("لون شخصيتك") and texts.has("✓")
	if OS.get_environment("OUT2") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT2"))
	print("NNT saved ", saved, " reloaded ", reloaded, " row ", row)
	print("NNT ", "PASS" if plate.text == "يوكي" and saved and reloaded and row else "FAIL")
	quit()

func _texts(n: Node) -> Array:
	var out: Array = []
	var stack: Array = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		for c in x.get_children():
			stack.append(c)
			if c is Label: out.append(c.text)
			elif c is Button: out.append(c.text)
	return out
