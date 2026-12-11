extends SceneTree
# phone Map app with place-type pins: near view (OUT) and whole-map view (OUT2). env OUT, OUT2
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	print("MAPICONS markers ", m.mapfly.markers.size())
	m.mapfly._open_map()
	for i in 6: await process_frame
	var ph = m.get_node("PhoneHost")
	print("MAPICONS phone open ", ph.is_open(), " map control ", m.mapfly.mapc != null, " overlay full ", m.mapfly.full)
	m.mapfly._me(); m.mapfly.mapc.queue_redraw()
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	m.mapfly._fit_view(m.mapfly.mapc); m.mapfly.mapc.queue_redraw()
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT2"))
	var kinds := {}
	for mk in m.mapfly.markers: kinds[mk.icon] = int(kinds.get(mk.icon, 0)) + 1
	var ok: bool = m.mapfly.markers.size() > 10 and ph.is_open() and m.mapfly.mapc != null and not m.mapfly.full
	for k in kinds: if m.mapfly._icon(k) == null: ok = false; print("MAPICONS missing ", k)
	print("MAPICONS ", "PASS" if ok else "FAIL")
	quit()
