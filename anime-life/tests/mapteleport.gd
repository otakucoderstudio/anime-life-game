extends SceneTree
# map: a friend's dot is tappable, the first tap picks them, the second moves us next to them
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var ph = root.find_child("PhoneHost", true, false)
	var mf = root.find_child("MapFly", true, false)
	net.on = true; net.role = "host"; net._spawn(2)
	net._me(2, "يوكي", Color(0.36, 0.75, 0.45))
	var av = net.avatars[2]
	av.global_position = net.player.global_position + Vector3(30, 0, -20)
	ph.open(); ph.open_app("map")
	for i in 12: await process_frame
	var hits: Array = mf._pl_hits
	print("MT hits ", hits.size(), " first ", hits[0] if hits.size() > 0 else "-")
	if hits.is_empty():
		print("MT FAIL"); quit(); return
	var sp: Vector2 = hits[0][1]
	var ev := InputEventMouseButton.new(); ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true; ev.position = sp
	mf._map_input(ev)
	print("MT picked ", mf._pl_pick)
	for i in 6: await process_frame
	if OS.get_environment("OUT2") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT2"))
	var before: Vector3 = net.player.global_position
	mf._map_input(ev)
	var after: Vector3 = net.player.global_position
	var d: float = Vector2(after.x - av.global_position.x, after.z - av.global_position.z).length()
	print("MT moved ", before.distance_to(after) > 5.0, " dist to friend ", snappedf(d, 0.01), " pick reset ", mf._pl_pick)
	for i in 6: await process_frame
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	var ok: bool = mf._pl_pick == 0 and before.distance_to(after) > 5.0 and d < 4.0
	print("MT ", "PASS" if ok else "FAIL")
	quit()
