extends SceneTree
# full map with place-type pins. env OUT
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	print("MAPICONS markers ", m.mapfly.markers.size())
	m.mapfly._open_map()
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	var kinds := {}
	for mk in m.mapfly.markers: kinds[mk.icon] = int(kinds.get(mk.icon, 0)) + 1
	print("MAPICONS kinds ", kinds)
	var ok: bool = m.mapfly.markers.size() > 10
	for k in kinds: if m.mapfly._icon(k) == null: ok = false; print("MAPICONS missing ", k)
	print("MAPICONS ", "PASS" if ok else "FAIL")
	quit()
