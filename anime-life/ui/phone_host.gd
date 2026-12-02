extends CanvasLayer
# Minimal phone screen host: five shells (lock, settings, chat, map, camera) drawn from Hotaru's rich9 skins v2 (PhoneSkins), one look selector,
# Arabic RTL labels in Noto Naskh Arabic. "v1" = the older phone_01 lock/home images. Shells only: no shop, trading or story screens.
# The phone button opens this host; its map shell has a button that opens the real map (ui/mapfly.gd).
const P := preload("res://ui/phone_skins.gd")
const FONT := "res://assets/fonts/NotoNaskhArabic-Regular.ttf"
const SCREENS := ["lock_screen", "app_settings", "app_chat", "app_map", "app_camera"]
const AR := {"lock_screen": "شاشة القفل", "app_settings": "الإعدادات", "app_chat": "الدردشة", "app_map": "الخريطة", "app_camera": "الكاميرا"}
var touch: Node = null
var mapfly: Node = null
var root: Control
var art: TextureRect
var title: Label
var look_label: Label
var map_btn: Button
var _looks: Array = []
var _li := -1   # -1 = v1
var _screen := "lock_screen"
var _font: Font
var _btns := {}

func _ready() -> void:
	layer = 30; visible = false
	_font = load(FONT)
	_looks = P.looks()
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(root)
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.72); dim.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(dim)
	art = TextureRect.new(); art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; art.stretch_mode = TextureRect.STRETCH_SCALE; art.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(art)
	title = _label(34); root.add_child(title)
	look_label = _label(22); look_label.text_direction = Control.TEXT_DIRECTION_LTR; root.add_child(look_label)
	for sname in SCREENS:
		var b := _button(AR[sname]); b.pressed.connect(func(): _show(sname)); root.add_child(b); _btns[sname] = b
	_btns["prev"] = _button("<"); _btns["prev"].pressed.connect(func(): _step(-1)); root.add_child(_btns["prev"])
	_btns["next"] = _button(">"); _btns["next"].pressed.connect(func(): _step(1)); root.add_child(_btns["next"])
	_btns["close"] = _button("إغلاق"); _btns["close"].pressed.connect(close); root.add_child(_btns["close"])
	map_btn = _button("فتح الخريطة"); map_btn.pressed.connect(func(): close(); if mapfly != null: mapfly._open_map()); root.add_child(map_btn)
	get_viewport().size_changed.connect(_layout)

func _label(sz: int) -> Label:
	var l := Label.new(); l.add_theme_font_override("font", _font); l.add_theme_font_size_override("font_size", sz)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.text_direction = Control.TEXT_DIRECTION_RTL; l.language = "ar"
	l.add_theme_color_override("font_color", Color.WHITE); l.add_theme_color_override("font_outline_color", Color.BLACK); l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(t: String) -> Button:
	var b := Button.new(); b.text = t; b.add_theme_font_override("font", _font); b.add_theme_font_size_override("font_size", 26); b.text_direction = Control.TEXT_DIRECTION_RTL; b.language = "ar"
	return b

func is_open() -> bool: return visible

func open() -> void:
	if visible: return
	visible = true
	if touch != null: touch.visible = false; touch.set_process_input(false)
	if mapfly != null: mapfly.thumb.visible = false; mapfly.finder.visible = false   # thumbnail and finder text sit at top left
	_show("lock_screen")

func close() -> void:
	visible = false
	if touch != null: touch.visible = true; touch.set_process_input(true)
	if mapfly != null and not mapfly.full: mapfly.thumb.visible = true; mapfly.finder.visible = true

func _step(d: int) -> void:
	_li += d
	if _li < -1: _li = _looks.size() - 1
	if _li >= _looks.size(): _li = -1
	_show(_screen)

func look_name() -> String:
	return "v1" if _li < 0 else String(_looks[_li]).trim_prefix("ui_")

func _show(sname: String) -> void:
	_screen = sname
	var tex: Texture2D = null; var sz := Vector2(540, 1170)
	if _li < 0:
		tex = load("res://assets/phones/ui/phone_01_%s.png" % ("lock" if sname == "lock_screen" else "ui"))
	else:
		var d: Dictionary = P.load_look(_looks[_li])
		var key := sname
		if d.screens.has(sname + "_closed"): key = sname + "_closed"   # Scroll Roll opens closed
		tex = d.screens[key].tex; sz = Vector2(d.screens[key].size)
	art.texture = tex
	art.set_meta("native", sz)
	title.text = AR[sname]; look_label.text = look_name()
	map_btn.visible = sname == "app_map"
	_layout()

func _layout() -> void:
	if not visible and root == null: return
	var s := get_viewport().get_visible_rect().size
	var col := 200.0; var bh := 70.0; var gap := 10.0
	var nat: Vector2 = art.get_meta("native") if art.has_meta("native") else Vector2(320, 650)
	var avail := Vector2(s.x - 2.0 * (col + 40.0), s.y - 100.0)
	var sc: float = minf(avail.x / nat.x, avail.y / nat.y); sc = minf(sc, 2.5)
	art.size = nat * sc; art.position = Vector2((s.x - art.size.x) / 2.0, 70.0 + (avail.y - art.size.y) / 2.0)
	title.size = Vector2(s.x, 56); title.position = Vector2(0, 8)
	var rx := s.x - col - 20.0
	for i in SCREENS.size():
		var b: Button = _btns[SCREENS[i]]; b.size = Vector2(col, bh); b.position = Vector2(rx, 80.0 + i * (bh + gap))
	map_btn.size = Vector2(col, bh); map_btn.position = Vector2(rx, 80.0 + 5 * (bh + gap) + 10.0)
	var lx := 20.0
	look_label.size = Vector2(col, 50); look_label.position = Vector2(lx, 190)
	_btns["prev"].size = Vector2(col / 2.0 - 5.0, bh); _btns["prev"].position = Vector2(lx, 250)
	_btns["next"].size = Vector2(col / 2.0 - 5.0, bh); _btns["next"].position = Vector2(lx + col / 2.0 + 5.0, 250)
	_btns["close"].size = Vector2(col, bh); _btns["close"].position = Vector2(lx, s.y - bh - 20.0)
