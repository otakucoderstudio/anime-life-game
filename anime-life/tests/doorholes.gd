extends SceneTree
# Every interior: does the door/window scan find the openings, and how big are they? AL_KIND unset = all kinds.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 15: await process_frame
	var img := Image.create(64, 36, false, Image.FORMAT_RGB8); img.fill(Color(0.4, 0.5, 0.7))
	m._door_tex = ImageTexture.create_from_image(img)
	var kinds: Array = m.interior_specs.keys()
	kinds.sort()
	for k in kinds:
		m.enter(String(k), Vector3(0, 0.1, 0))
		if m.interior == null: print("HOLE %-18s build failed" % k); continue
		var hs: Array = m.interior._holes
		var txt := ""
		for h in hs: txt += " [%.2f..%.2f top %.2f]" % [h[0], h[1], h[2]]
		print("HOLE %-18s door_x %.2f holes %d%s" % [k, float(m.interior_specs[k].get("door_x", 0.0)), hs.size(), txt])
		m.exit_interior()
	print("HOLE done")
	quit()
