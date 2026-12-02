extends SceneTree
# phone Settings app: the quality page cycles the tiers. env OUT
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open(); h.open_app("settings")
	for i in 3: await process_frame
	var Q = root.get_node("Quality")
	var t0: int = Q.tier
	var btns := []
	for b in h.content.find_children("*", "Button", true, false): if (b as Button).text == ">": btns.append(b)
	print("PQ buttons ", btns.size())
	btns[btns.size() - 1].pressed.emit()
	await process_frame
	var t1: int = Q.tier
	print("PQ tier ", t0, " -> ", t1)
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	print("PQ ", "PASS" if t1 == (t0 + 1) % Q.CYCLE else "FAIL")
	quit()
