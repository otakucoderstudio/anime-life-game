extends RefCounted
# Camera and Gallery apps: the shutter hides the phone for two frames, grabs the game view and saves a PNG in user://photos.
# Gallery browses those photos, opens one big and deletes it. State stays on the host (h._cam_prev / h._photo_gen / h._gal_view)
# because close() bumps _photo_gen while the shutter is mid-await.
const DIR := "user://photos"

static func files() -> Array:
	var out := []
	var d := DirAccess.open(DIR)
	if d == null: return out
	for f in d.get_files(): if f.ends_with(".png"): out.append(f)
	out.sort()
	return out

static func show(h, f: String) -> void:
	if h._cam_prev == null: return
	var im := Image.load_from_file("%s/%s" % [DIR, f])
	if im != null: h._cam_prev.texture = ImageTexture.create_from_image(im)

static func take(h) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var gen: int = h._photo_gen
	h.visible = false
	if h.held != null: h.held.visible = false
	await h.get_tree().process_frame; await h.get_tree().process_frame
	var im: Image = h.get_viewport().get_texture().get_image()
	if gen == h._photo_gen:   # close() ran during the two frames: do not pop the phone open again
		h.visible = true
		if h.held != null: h.held.visible = true
	if im == null: return ""
	var dt := Time.get_datetime_dict_from_system(false)
	var f := "photo_%04d%02d%02d_%02d%02d%02d.png" % [dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second]
	f = f.trim_suffix(".png") + "_%03d.png" % (Time.get_ticks_msec() % 1000)   # two shots in the same second no longer overwrite each other
	if im.save_png("%s/%s" % [DIR, f]) != OK: return ""
	if h._app == "camera": h.open_app("camera")
	return f

static func build(h, cw: float, ch: float) -> void:
	var u: float = h._u
	h._title("الكاميرا", cw)
	var fl: Array = files()
	var ph := ch * 0.5
	var fr := Panel.new(); fr.add_theme_stylebox_override("panel", h._sb(Color(0, 0, 0, 0.55), 8 * u)); fr.position = Vector2(8 * u, 52 * u); fr.size = Vector2(cw - 16 * u, ph); h.content.add_child(fr)
	h._cam_prev = TextureRect.new(); h._cam_prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; h._cam_prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h._cam_prev.position = Vector2(8 * u, 52 * u); h._cam_prev.size = fr.size; h.content.add_child(h._cam_prev)
	if fl.size() > 0: show(h, fl[fl.size() - 1])
	else:
		var e = h._lbl("لا توجد صور بعد", 14, Color(1, 1, 1, 0.7)); e.position = Vector2(0, 52 * u + ph * 0.45); e.size = Vector2(cw, 30 * u); h.content.add_child(e)
	var sh = h._btn("التقاط", 18, h._accent, Color.WHITE); sh.position = Vector2(cw * 0.25, 52 * u + ph + 10 * u); sh.size = Vector2(cw * 0.5, 44 * u)
	sh.pressed.connect(func(): take(h)); h.content.add_child(sh)
	var n: int = fl.size()
	var tw := (cw - 16 * u) / 4.0
	for i in range(maxi(0, n - 4), n):
		var f: String = fl[i]
		var b := Button.new(); b.flat = true; b.focus_mode = Control.FOCUS_NONE
		var im := Image.load_from_file("%s/%s" % [DIR, f])
		if im != null: im.resize(96, 54); b.icon = ImageTexture.create_from_image(im); b.expand_icon = true
		b.position = Vector2(8 * u + (i - maxi(0, n - 4)) * tw, 52 * u + ph + 64 * u); b.size = Vector2(tw - 4 * u, tw * 0.6)
		b.pressed.connect(func(): show(h, f)); h.content.add_child(b)

static func gallery(h, cw: float, ch: float) -> void:
	var u: float = h._u
	h._title("المعرض", cw)
	var fl: Array = files()
	if h._gal_view != "" and not fl.has(h._gal_view): h._gal_view = ""
	if h._gal_view != "":
		var im := Image.load_from_file("%s/%s" % [DIR, h._gal_view])
		var tr := TextureRect.new(); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if im != null: tr.texture = ImageTexture.create_from_image(im)
		tr.position = Vector2(6 * u, 52 * u); tr.size = Vector2(cw - 12 * u, ch * 0.55); h.content.add_child(tr)
		var bk = h._btn("رجوع", 14, Color(1, 1, 1, 0.14)); bk.position = Vector2(10 * u, ch - 50 * u); bk.size = Vector2(cw * 0.42, 40 * u); bk.pressed.connect(func(): h._gal_view = ""; h.open_app("gallery")); h.content.add_child(bk)
		var dl = h._btn("حذف", 14, Color(0.7, 0.2, 0.25)); dl.position = Vector2(cw * 0.5 + 4 * u, ch - 50 * u); dl.size = Vector2(cw * 0.42, 40 * u)
		var fn: String = h._gal_view
		dl.pressed.connect(func(): DirAccess.remove_absolute("%s/%s" % [DIR, fn]); h._gal_view = ""; h.open_app("gallery")); h.content.add_child(dl)
		return
	if fl.size() == 0:
		var e = h._lbl("لا توجد صور بعد. التقط صورة من الكاميرا.", 14, Color(1, 1, 1, 0.7)); e.position = Vector2(8 * u, ch * 0.4); e.size = Vector2(cw - 16 * u, 60 * u); e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(e)
		return
	var cols := 3; var m := 6.0 * u; var tw := (cw - m * (cols + 1)) / cols
	var shown: Array = fl.duplicate(); shown.reverse(); shown = shown.slice(0, 15)
	for i in shown.size():
		var f: String = shown[i]
		var b := Button.new(); b.flat = true; b.focus_mode = Control.FOCUS_NONE
		var im := Image.load_from_file("%s/%s" % [DIR, f])
		if im != null: im.resize(160, 90); b.icon = ImageTexture.create_from_image(im); b.expand_icon = true
		b.position = Vector2(m + (i % cols) * (tw + m), 52 * u + (i / cols) * (tw * 0.62 + m)); b.size = Vector2(tw, tw * 0.56)
		b.pressed.connect(func(): h._gal_view = f; h.open_app("gallery")); h.content.add_child(b)
