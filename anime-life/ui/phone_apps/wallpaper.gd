extends RefCounted
# Phone wallpaper from a real image, plus the font size setting. Godot 4.3 has no Android system picker (the Photo Picker needs a plugin), so the picker is an in-phone file browser;
# the chosen image is copied to user://wallpaper.png (downscaled), so the permission is only needed while browsing. Needs READ_MEDIA_IMAGES (Android 13+) / READ_EXTERNAL_STORAGE.
const CFG := "user://phone_look.cfg"
const SCALES := [0.85, 1.0, 1.15, 1.3]
const ISCALES := [0.85, 1.0, 1.15, 1.3]
const INAMES := ["صغير", "عادي", "كبير", "كبير جدا"]
const NAMES := ["صغير", "عادي", "كبير", "كبير جدا"]
static func load_cfg(h) -> void:
	var cf = ConfigFile.new()
	if cf.load(CFG) == OK:
		h._fs = float(cf.get_value("look", "font_scale", 1.0))
		h._icon_scale = float(cf.get_value("look", "icon_scale", 1.15))
static func save_cfg(h) -> void:
	var cf = ConfigFile.new(); cf.set_value("look", "font_scale", h._fs); cf.set_value("look", "icon_scale", h._icon_scale); cf.save(CFG)
static func has_wall() -> bool: return FileAccess.file_exists("user://wallpaper.png")
static func is_img(f: String) -> bool:
	var l = f.to_lower(); return l.ends_with(".jpg") or l.ends_with(".jpeg") or l.ends_with(".png") or l.ends_with(".webp")
# the wallpaper layer, added first in the screen (under the status bar and content), with a dark veil so text stays readable
static func add_layer(h, screen: Control) -> void:
	if not has_wall(): return
	var im = Image.load_from_file(ProjectSettings.globalize_path("user://wallpaper.png"))
	if im == null: return
	var tr = TextureRect.new(); tr.texture = ImageTexture.create_from_image(im); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; tr.position = Vector2.ZERO; tr.size = screen.size; screen.add_child(tr)
	var veil = ColorRect.new(); veil.color = Color(0, 0, 0, 0.35); veil.mouse_filter = Control.MOUSE_FILTER_IGNORE; veil.size = screen.size; screen.add_child(veil)
static func choose(h, path: String) -> bool:
	var im = Image.load_from_file(path)
	if im == null: return false
	var mx = 1280
	if im.get_height() > mx: im.resize(int(im.get_width() * float(mx) / im.get_height()), mx, Image.INTERPOLATE_BILINEAR)
	if im.save_png("user://wallpaper.png") != OK: return false
	h._wp_browse = ""; h._layout(); h.open_app("settings"); return true
static func reset(h) -> void:
	if has_wall(): DirAccess.remove_absolute(ProjectSettings.globalize_path("user://wallpaper.png"))
	h._layout(); h.open_app("settings")
# settings rows: font size and wallpaper (called from the Settings page)
static func rows(h, cw: float, y0: float) -> void:
	var l = h._lbl("حجم الخط", 14, Color(1, 1, 1, 0.8)); l.position = Vector2(0, y0); l.size = Vector2(cw, 24 * h._u); h.content.add_child(l)
	var idx = 1
	for i in SCALES.size(): if absf(SCALES[i] - h._fs) < 0.01: idx = i
	var nm = h._lbl(NAMES[idx], 15, Color.WHITE); nm.position = Vector2(0, y0 + 30 * h._u); nm.size = Vector2(cw, 28 * h._u); h.content.add_child(nm)
	for d in [-1, 1]:
		var b = h._btn(">" if d > 0 else "<", 20, h._accent, Color.WHITE, false); b.position = Vector2(cw * (0.7 if d > 0 else 0.1), y0 + 24 * h._u); b.size = Vector2(cw * 0.2, 40 * h._u)
		var dd: int = d; b.pressed.connect(func():
			h._fs = SCALES[clampi(idx + dd, 0, SCALES.size() - 1)]; save_cfg(h); h._layout(); h.open_app("settings")); h.content.add_child(b)
	var w = h._lbl("الخلفية", 14, Color(1, 1, 1, 0.8)); w.position = Vector2(0, y0 + 76 * h._u); w.size = Vector2(cw, 24 * h._u); h.content.add_child(w)
	var pick = h._btn("اختيار صورة", 13, h._accent.darkened(0.1)); pick.position = Vector2(cw * 0.06, y0 + 106 * h._u); pick.size = Vector2(cw * 0.5, 38 * h._u)
	pick.pressed.connect(func():
		if OS.get_name() == "Android": OS.request_permissions()
		h._wp_browse = h._mus_start_path(); h._wp_page = 0; h.open_app("settings")); h.content.add_child(pick)
	var rs = h._btn("افتراضي", 13, Color(1, 1, 1, 0.14)); rs.position = Vector2(cw * 0.6, y0 + 106 * h._u); rs.size = Vector2(cw * 0.34, 38 * h._u)
	rs.pressed.connect(func(): reset(h)); h.content.add_child(rs)
	# app tile icon size (Marwan: make the icons bigger, and let the player set it here)
	var il = h._lbl("حجم أيقونات التطبيقات", 14, Color(1, 1, 1, 0.8)); il.position = Vector2(0, y0 + 158 * h._u); il.size = Vector2(cw, 24 * h._u); h.content.add_child(il)
	var iidx = 2
	for i in ISCALES.size(): if absf(ISCALES[i] - h._icon_scale) < 0.01: iidx = i
	var inm = h._lbl(INAMES[iidx], 15, Color.WHITE); inm.position = Vector2(0, y0 + 188 * h._u); inm.size = Vector2(cw, 28 * h._u); h.content.add_child(inm)
	for d in [-1, 1]:
		var ib = h._btn(">" if d > 0 else "<", 20, h._accent, Color.WHITE, false); ib.position = Vector2(cw * (0.7 if d > 0 else 0.1), y0 + 182 * h._u); ib.size = Vector2(cw * 0.2, 40 * h._u)
		var di: int = d; ib.pressed.connect(func():
			h._icon_scale = ISCALES[clampi(iidx + di, 0, ISCALES.size() - 1)]; save_cfg(h); h._layout(); h.open_app("settings")); h.content.add_child(ib)
static func browser(h, cw: float, ch: float) -> void:
	h._title("اختر صورة", cw)
	var pl = h._lbl(h._wp_browse, 11, Color(1, 1, 1, 0.7), false); pl.position = Vector2(4 * h._u, 48 * h._u); pl.size = Vector2(cw - 8 * h._u, 22 * h._u); pl.clip_text = true; h.content.add_child(pl)
	var items = []   # [name, is_dir]
	var d = DirAccess.open(h._wp_browse)
	if d != null:
		var dirs = d.get_directories(); dirs.sort()
		for f in dirs: if not f.begins_with("."): items.append([f, true])
		var fs = d.get_files(); fs.sort()
		for f in fs: if is_img(f): items.append([f, false])
	var y = 74.0 * h._u; var per := 6
	var up = h._btn("..", 14, Color(1, 1, 1, 0.14), Color.WHITE, false); up.position = Vector2(8 * h._u, y); up.size = Vector2(cw - 16 * h._u, 34 * h._u)
	up.pressed.connect(func(): h._wp_browse = h._wp_browse.get_base_dir(); h._wp_page = 0; h.open_app("settings")); h.content.add_child(up); y += 38 * h._u
	h._wp_page = clampi(h._wp_page, 0, maxi(0, (items.size() - 1) / per))
	for i in range(h._wp_page * per, mini(items.size(), (h._wp_page + 1) * per)):
		var nm: String = items[i][0]; var isd: bool = items[i][1]
		var b = h._btn((nm + " /") if isd else nm, 13, Color(1, 1, 1, 0.1) if isd else h._accent.darkened(0.45), Color.WHITE, false); b.position = Vector2(8 * h._u, y); b.size = Vector2(cw - 16 * h._u, 34 * h._u); b.clip_text = true
		b.pressed.connect(func():
			if isd: h._wp_browse = h._wp_browse.path_join(nm); h._wp_page = 0; h.open_app("settings")
			else: choose(h, h._wp_browse.path_join(nm))); h.content.add_child(b); y += 38 * h._u
	if items.size() > per:
		for bb in [["▲", 0.1, -1], ["▼", 0.6, 1]]:
			var pg = h._btn(bb[0], 12, Color(1, 1, 1, 0.14), Color.WHITE, false); pg.position = Vector2(cw * bb[1], 74 * h._u + 38 * h._u * (per + 1)); pg.size = Vector2(cw * 0.3, 28 * h._u)
			var dd: int = bb[2]; pg.pressed.connect(func(): h._wp_page += dd; h.open_app("settings")); h.content.add_child(pg)
	var cn = h._btn("إلغاء", 13, Color(1, 1, 1, 0.14)); cn.position = Vector2(8 * h._u, ch - 46 * h._u); cn.size = Vector2(cw - 16 * h._u, 40 * h._u)
	cn.pressed.connect(func(): h._wp_browse = ""; h.open_app("settings")); h.content.add_child(cn)
