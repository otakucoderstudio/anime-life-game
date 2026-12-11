extends SceneTree
# the train on the phone map: marker runs the whole set. env OUT
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var t = m.train
	t.set_process(false); t.dir = -1.0; t.z = t.stop_z_for(-1.0); t._place()
	for i in 3: await process_frame
	var found := {}
	for tg in m.mapfly.targets: found[String(tg.label)] = tg
	print("XX targets ", found.keys(), " train len ", found.get("Train", {}).get("len", -1), " span ", t.span())
	m.mapfly._open_map()
	for i in 6: await process_frame
	m.mapfly._me(); m.mapfly.mapc.queue_redraw()
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	print("XX finder ", m.mapfly.finder.text)
	var ok: bool = found.has("Train") and absf(float(found["Train"].get("len", 0.0)) - t.span()) < 0.01
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
