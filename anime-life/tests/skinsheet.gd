extends SceneTree
# Draws each look's screens side by side at native size (scaled to fit 1280 wide) through PhoneSkins; saves /downloads/skin_<look>.png and prints size checks.
func _initialize():
	var P = load("res://ui/phone_skins.gd")
	root.size = Vector2i(1280, 720)
	var bg := ColorRect.new(); bg.color = Color(0.15, 0.16, 0.2); bg.size = Vector2(1280, 720); root.add_child(bg)
	for look in P.looks():
		var d: Dictionary = P.load_look(look)
		var names: Array = d.screens.keys(); names.sort()
		for c in bg.get_children(): c.queue_free()
		await process_frame
		var x := 10.0; var maxh := 0.0; var tot := 0.0
		for n in names: tot += d.screens[n].size.x + 10
		var sc: float = minf(1.0, 1260.0 / tot)
		if names.size() > 5: sc = minf(sc, 1.0)
		var row := 0; var y := 10.0
		for n in names:
			var s: Dictionary = d.screens[n]
			var tr := TextureRect.new(); tr.texture = s.tex; tr.size = Vector2(s.size) * sc; tr.position = Vector2(x, y); tr.stretch_mode = TextureRect.STRETCH_SCALE; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg.add_child(tr)
			var ok: bool = s.tex != null and Vector2i(s.tex.get_size()) == s.size
			if not ok: print("SIZE MISMATCH ", look, " ", n)
			x += s.size.x * sc + 10
			if x > 1100 and n != names[-1]: x = 10; y += 360
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/skin_%s.png" % look)
		print("LOOK ", look, " ", names.size(), " screens sc=", sc)
	quit()
