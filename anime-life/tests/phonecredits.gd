extends SceneTree
# Credits app (المطورون) in the phone: tile on the home grid, the screen draws the developer, company and rights line.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var ph = root.find_child("PhoneHost", true, false)
	ph.open()
	for i in 6: await process_frame
	var ok := true
	ph.open_app("home")
	for i in 4: await process_frame
	ph.sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 4: await process_frame
	ph.sub.get_texture().get_image().save_png("/downloads/credits_home.png")
	var tile := false
	for c in ph.content.get_children():
		if c is Button and c.get_child_count() > 0:
			for k in c.get_children():
				if k is Label and String(k.text) == "المطورون": tile = true
	print("PC tile ", tile)
	if not tile: ok = false
	ph.open_app("dev")
	for i in 5: await process_frame
	ph.sub.get_texture().get_image().save_png("/downloads/credits_app.png")
	var texts := []
	for c in ph.content.get_children():
		if c is Label: texts.append(String(c.text))
	print("PC texts ", JSON.stringify(texts))
	var yr: int = Time.get_datetime_dict_from_system(false).year
	if texts.count("مروان محمد فتحي يونس") != 1: ok = false
	if not ("亗 Otaku Coder Studio 亗" in texts): ok = false
	if not ("Marwan Muhammad Fathi Younes" in texts): ok = false
	var rights := false
	for t in texts:
		if t.contains("© %d Otaku Coder Studio" % yr) and t.contains("جميع الحقوق محفوظة"): rights = true
	if not ("المساهمون في تصحيح الأخطاء" in texts and "أحمد محمد نوبي عصران" in texts and "معاذ ممدوح سيد أحمد" in texts): ok = false
	print("PC rights ", rights)
	if not rights: ok = false
	print("PC ", "PASS" if ok else "FAIL")
	quit()
