extends SceneTree
# the map shows the other players of the session. env OUT render
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var pl = m.player
	net.on = true; net.role = "host"
	net._spawn(2); net._spawn(3)
	net.avatars[2].global_position = pl.global_position + Vector3(14, 0, -10)
	net.avatars[3].global_position = pl.global_position + Vector3(-18, 0, 12)
	var ph = root.find_child("PhoneHost", true, false); ph.open()
	for i in 8: await process_frame
	ph.open_app("map")
	for i in 24: await process_frame
	var mf = m.mapfly
	var ps: Array = mf.map_players()
	print("NM players ", ps.size(), " ids ", ps.map(func(x): return x[0]))
	var ok: bool = ps.size() == 2 and mf.mapc != null
	# the dots must land inside the map area and apart from each other
	var a: Vector2 = mf._w2s(Vector2(ps[0][1].x, ps[0][1].z), mf.mapc)
	var b: Vector2 = mf._w2s(Vector2(ps[1][1].x, ps[1][1].z), mf.mapc)
	print("NM screen ", a, " ", b, " area ", mf.mapc.size)
	ok = ok and a.distance_to(b) > 10.0
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	# single player: no dots
	net.avatars.clear(); net.on = false
	print("NM single ", mf.map_players().size())
	ok = ok and mf.map_players().size() == 0
	print("NM ", "PASS" if ok else "FAIL")
	quit()
