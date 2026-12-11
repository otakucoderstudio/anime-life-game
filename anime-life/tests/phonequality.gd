extends SceneTree
# phone Settings app: the quality row cycles the tiers with its < > buttons. env OUT
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open(); h.open_app("settings")
	for i in 3: await process_frame
	var Q = root.get_node("Quality")
	var t0: int = Q.tier
	# the quality row is the < > pair beside the tier-name label; the settings page has more rows below it
	var nm: Label = null
	for l in h.content.find_children("*", "Label", true, false):
		if (l as Label).text == String(Q.cfg().name): nm = l
	var best: Button = null
	if nm != null:
		for b in h.content.find_children("*", "Button", true, false):
			var bb := b as Button
			if bb.text == ">" and (best == null or absf(bb.position.y - nm.position.y) < absf(best.position.y - nm.position.y)): best = bb
	print("PQ quality button at ", best.position if best != null else Vector2(-1, -1))
	if best == null: print("PQ FAIL no button"); quit(); return
	best.pressed.emit()
	for i in 4: await process_frame
	var t1: int = Q.tier
	print("PQ tier ", t0, " -> ", t1, " manual ", Q.manual)
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	print("PQ ", "PASS" if t1 == (t0 + 1) % Q.CYCLE else "FAIL")
	quit()
