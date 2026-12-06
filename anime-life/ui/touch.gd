extends CanvasLayer
# Virtual joystick (left half), drag-to-look (right half), jump button. Sizes follow the real viewport, so wide phones work.
var _jump := false
var sprint := false   # the Sprint button is held (Shift on desktop is read by the player)
var sbtn: Button
var mbtn: Button      # menu (opens the quality menu, same as the Quality button)
var pbtn: Button      # phone (opens the map)
const SMALL_D := 88.0
signal quality_pressed
signal sit_pressed
signal sleep_pressed
signal dance_pressed
signal view_pressed
signal cam_pressed
var sitbtn: Button   # HUD: Sit (anywhere) / Stand
var slpbtn: Button   # HUD: Sleep (anywhere)
var dncbtn: Button   # HUD: Dance, shown only while standing in the dance car
var cbtn: Button     # HUD: Cam. The label is the distance a tap gives you, in metres
var vbtn: Button     # HUD: View. The label is the view the tap gives you, so "3rd" means you are in first person now
var move := Vector2.ZERO
var _look := Vector2.ZERO
var _stick_id := -1
var _look_id := -1
var _knob := Vector2.ZERO
const RADIUS := 80.0
var base: TextureRect
var knob: TextureRect
var _olabel: Label   # text of the interact prompt (the art is an icon only)
# Icon set switch. false = current touch icons (default). Set true to use the gold set from PR #135 (assets/ui/gold).
const USE_GOLD_ICONS := false
const UI := "res://assets/ui/gold/" if USE_GOLD_ICONS else "res://assets/ui/touch/"
const BASE_D := 240.0   # joystick ring size on screen (art is 512 px)
const KNOB_D := 80.0    # knob size on screen (art is 256 px); travel stays RADIUS so the knob stays inside the ring
const BTN_D := 120.0    # round action buttons (art is 256 px)
var _tex := {}
var btn: Button
var qbtn: Button
var perf: Label
var hint: Label
var obtn: Button   # "Open" prompt, shown only next to a door
var obtn2: Button  # second prompt above the first (a bus seat pair: aisle seat and window seat)
var _open := false
var _open2 := false
var drv: Node = null   # the driving HUD: while it is active the stick is unused, its controls take the touches
var phone_host: Node = null   # the phone screen host (ui/phone_host.gd); the phone button opens it
var extra: Node = null   # the map/fly layer: its controls (map, Fly, Up, Down) must not start the stick or the look drag
func _on_extra(pos: Vector2) -> bool:
	for hb in [sitbtn, slpbtn]:
		if hb != null and hb.visible and hb.get_global_rect().grow(10).has_point(pos): return true
	if extra == null: return false
	for c in extra.excl:
		if c.visible and c.get_global_rect().grow(8).has_point(pos): return true
	return false

# true when a screen point lands on one of our controls: the grab layer must not steal a button press
func ui_hit(pos: Vector2) -> bool:
	for c in [base, knob, btn, sbtn, mbtn, pbtn, qbtn, sitbtn, slpbtn, dncbtn, vbtn, cbtn, obtn, obtn2]:
		if c != null and c.visible and c.get_global_rect().grow(10).has_point(pos): return true
	return _on_extra(pos)

func _origin() -> Vector2:
	var s := get_viewport().get_visible_rect().size
	return Vector2(190, s.y - 170)

func _ready() -> void:
	layer = 50
	base = _img("joystick_base_normal", BASE_D); knob = _img("joystick_knob_normal", KNOB_D)
	add_child(base); add_child(knob)
	btn = _art_button("btn_jump", BTN_D); btn.button_down.connect(func(): _jump = true); add_child(btn)
	sbtn = _art_button("btn_sprint", 100.0); sbtn.button_down.connect(func(): sprint = true); sbtn.button_up.connect(func(): sprint = false); add_child(sbtn)
	mbtn = _art_button("btn_menu", SMALL_D); mbtn.pressed.connect(func(): quality_pressed.emit()); add_child(mbtn)
	pbtn = _art_button("btn_phone", SMALL_D); pbtn.pressed.connect(func(): if phone_host != null: phone_host.open() elif extra != null and not extra.full: extra._open_map()); add_child(pbtn)   # opens the phone host (ui/phone_host.gd); its map shell opens the real map
	qbtn = Button.new(); qbtn.custom_minimum_size = Vector2(240, 70)
	qbtn.add_theme_font_size_override("font_size", 22); qbtn.pressed.connect(func(): quality_pressed.emit()); add_child(qbtn)
	dncbtn = Button.new(); dncbtn.text = "Dance"; dncbtn.focus_mode = Control.FOCUS_NONE
	dncbtn.custom_minimum_size = Vector2(112, 60); dncbtn.size = Vector2(112, 60); dncbtn.add_theme_font_size_override("font_size", 22)
	dncbtn.visible = false
	dncbtn.pressed.connect(func(): dance_pressed.emit()); add_child(dncbtn)
	for spec in [["Sit", "sit"], ["Sleep", "sleep"]]:
		var hb := Button.new(); hb.text = spec[0]; hb.focus_mode = Control.FOCUS_NONE; hb.custom_minimum_size = Vector2(112, 60); hb.size = Vector2(112, 60); hb.add_theme_font_size_override("font_size", 22)
		var sg: String = spec[1]; hb.pressed.connect(func(): (sit_pressed if sg == "sit" else sleep_pressed).emit()); add_child(hb)
		if sg == "sit": sitbtn = hb
		else: slpbtn = hb
	vbtn = Button.new(); vbtn.text = "3rd"; vbtn.focus_mode = Control.FOCUS_NONE
	vbtn.custom_minimum_size = Vector2(112, 60); vbtn.size = Vector2(112, 60); vbtn.add_theme_font_size_override("font_size", 22)
	vbtn.visible = false
	vbtn.pressed.connect(func(): view_pressed.emit()); add_child(vbtn)
	cbtn = Button.new(); cbtn.text = "2.9m"; cbtn.focus_mode = Control.FOCUS_NONE
	cbtn.custom_minimum_size = Vector2(112, 60); cbtn.size = Vector2(112, 60); cbtn.add_theme_font_size_override("font_size", 22)
	cbtn.visible = false
	cbtn.pressed.connect(func(): cam_pressed.emit()); add_child(cbtn)
	hint = Label.new(); hint.add_theme_font_size_override("font_size", 30); hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 8); hint.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(hint)
	# One line, big enough to read in a photo of the phone: ms, fps, draws, triangles, quality tier. Off by default,
	# turned on from the settings app; AL_PERF=1 turns it on for a screenshot pass.
	perf = Label.new(); perf.add_theme_font_size_override("font_size", 40); perf.add_theme_color_override("font_outline_color", Color.BLACK)
	perf.add_theme_constant_override("outline_size", 10); perf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	perf.size = Vector2(1240, 60); perf.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	perf.position = Vector2(24, 160); perf.visible = false; add_child(perf)
	obtn = _art_button("btn_interact", BTN_D); obtn.visible = false; obtn.button_down.connect(func(): _open = true); add_child(obtn)
	obtn2 = _art_button("btn_interact", BTN_D); obtn2.visible = false; obtn2.button_down.connect(func(): _open2 = true); add_child(obtn2)
	for ob in [obtn, obtn2]:   # the text stays in .text for the game logic and tests; it is drawn by a label beside the icon
		ob.add_theme_color_override("font_color", Color(0, 0, 0, 0)); ob.add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
		ob.add_theme_color_override("font_hover_color", Color(0, 0, 0, 0)); ob.add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))
		var lb := Label.new(); lb.name = "Text"; lb.add_theme_font_size_override("font_size", 30); lb.add_theme_color_override("font_outline_color", Color.BLACK)
		lb.add_theme_constant_override("outline_size", 8); lb.mouse_filter = Control.MOUSE_FILTER_IGNORE; lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lb.size = Vector2(300, 50); lb.position = Vector2(-310, BTN_D / 2.0 - 25.0); ob.add_child(lb)
	get_viewport().size_changed.connect(_layout)
	_layout()

# Android: if the app is paused or loses focus while a finger is down, the release never arrives and the stick/look stay latched (the player keeps walking on resume)
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_stick_id = -1; _look_id = -1; move = Vector2.ZERO; _look = Vector2.ZERO; sprint = false; _jump = false; _open = false; _open2 = false
		if base != null and knob != null: _stick_look(false); knob.position = _origin() - Vector2(KNOB_D, KNOB_D) * 0.5

func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	base.position = _origin() - Vector2(BASE_D, BASE_D) * 0.5
	knob.position = _origin() - Vector2(KNOB_D, KNOB_D) * 0.5
	btn.position = Vector2(s.x - BTN_D - 30, 24)
	qbtn.position = Vector2(s.x - 260, 24 + BTN_D + 10)
	sitbtn.position = Vector2(s.x - 380, 24 + BTN_D + 90); slpbtn.position = Vector2(s.x - 260, 24 + BTN_D + 90); dncbtn.position = Vector2(s.x - 140, 24 + BTN_D + 90); vbtn.position = Vector2(s.x - 500, 24 + BTN_D + 90); cbtn.position = Vector2(s.x - 620, 24 + BTN_D + 90)
	sbtn.position = Vector2(s.x - 100 - 40, s.y * 0.5 - 20)
	mbtn.position = Vector2(s.x - BTN_D - 30 - SMALL_D - 12, 40)
	pbtn.position = Vector2(s.x - BTN_D - 30 - 2.0 * SMALL_D - 24, 40)
	hint.position = Vector2(24, 24)
	perf.position = Vector2(24, 160); perf.size = Vector2(s.x - 48, 60)
	obtn.position = Vector2(s.x - BTN_D - 30, s.y - BTN_D - 30)
	obtn2.position = Vector2(s.x - BTN_D - 30, s.y - 2.0 * BTN_D - 44)

func _t(nm: String) -> Texture2D:
	if not _tex.has(nm): _tex[nm] = load(UI + nm + ".png")
	return _tex[nm]

func _img(nm: String, d: float) -> TextureRect:
	var r := TextureRect.new(); r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture = _t(nm); r.custom_minimum_size = Vector2(d, d); r.size = Vector2(d, d); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# round art button: the pressed art shows while the finger is really down on it (Button pressed state), not on hover
func _art_button(nm: String, d: float) -> Button:
	var b := Button.new(); b.custom_minimum_size = Vector2(d, d); b.size = Vector2(d, d); b.focus_mode = Control.FOCUS_NONE
	var n := StyleBoxTexture.new(); n.texture = _t(nm + "_normal")
	var p := StyleBoxTexture.new(); p.texture = _t(nm + "_pressed")
	for k in ["normal", "hover", "focus", "disabled"]: b.add_theme_stylebox_override(k, n)
	b.add_theme_stylebox_override("pressed", p)
	return b

func _process(dt: float) -> void:
	_perf_tick(dt)
	var show: bool = not (drv != null and drv.active) and not (extra != null and extra.full)
	for b in [sbtn, mbtn, pbtn]: b.visible = show
	if not show: sprint = false

var _ms := 16.7          # smoothed frame time, ms
func _perf_tick(dt: float) -> void:
	if perf == null: return
	var q := get_node_or_null("/root/Quality")
	var on: bool = (q != null and q.perf_overlay) or OS.get_environment("AL_PERF") == "1"
	perf.visible = on
	if not on: return
	if dt > 0.0 and dt < 1.0: _ms = lerpf(_ms, dt * 1000.0, 0.08)
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	perf.text = "%.1f ms %d fps | %s draws | %s tris | %s" % [_ms, int(round(1000.0 / maxf(_ms, 0.1))), _thou(draws), _thou(tris), (q.cfg().name if q != null else "?")]

func _thou(n: int) -> String:
	var s := str(absi(n)); var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out; c += 1
		if c % 3 == 0 and i > 0: out = "," + out
	return out

func _stick_look(on: bool) -> void:
	base.texture = _t("joystick_base_active" if on else "joystick_base_normal")
	knob.texture = _t("joystick_knob_pressed" if on else "joystick_knob_normal")

func show_open(text: String) -> void:
	obtn.text = text; obtn.visible = true; obtn.get_node("Text").text = text

func hide_open() -> void:
	obtn.visible = false; obtn2.visible = false

func show_open2(text: String) -> void:
	obtn2.text = text; obtn2.visible = true; obtn2.get_node("Text").text = text

func take_open2() -> bool:
	var o := _open2; _open2 = false
	return o

# true once per tap on the Open button, or once per press of Enter or E (desktop). Space is jump and no longer opens doors.
var _key_was := false
func take_open() -> bool:
	var o := _open; _open = false
	var k := Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or Input.is_key_pressed(KEY_E)
	var edge := k and not _key_was
	_key_was = k
	return o or edge

func take_jump() -> bool:
	var j := _jump; _jump = false; return j

func take_look() -> Vector2:
	var l := _look; _look = Vector2.ZERO; return l

func _stick_to(pos: Vector2) -> void:
	var d := (pos - _origin()).limit_length(RADIUS)
	knob.position = _origin() + d - Vector2(KNOB_D, KNOB_D) * 0.5
	move = d / RADIUS

func _input(e: InputEvent) -> void:
	var half := get_viewport().get_visible_rect().size.x * 0.5
	var s := get_viewport().get_visible_rect().size
	if e is InputEventScreenTouch:
		var pos: Vector2 = e.position
		if e.pressed:
			if phone_host != null and phone_host.visible and phone_host.has_method("kind_at") and phone_host.kind_at(pos) != "": return
			if _on_extra(pos): return
			if drv != null and drv.active:
				if drv.hit(pos): return
				if pos.x >= half and _look_id == -1 and not (obtn.visible and obtn.get_global_rect().grow(10).has_point(pos)): _look_id = e.index
				return
			if pos.x < half and _stick_id == -1:
				_stick_id = e.index; _stick_look(true); _stick_to(pos)
			elif pos.x >= half and _look_id == -1 and not (btn.get_global_rect().grow(10).has_point(pos) or sbtn.get_global_rect().grow(10).has_point(pos) or mbtn.get_global_rect().grow(10).has_point(pos) or pbtn.get_global_rect().grow(10).has_point(pos) or qbtn.get_global_rect().grow(10).has_point(pos) or (obtn.visible and obtn.get_global_rect().grow(10).has_point(pos)) or (obtn2.visible and obtn2.get_global_rect().grow(10).has_point(pos))):
				_look_id = e.index
		else:
			if e.index == _stick_id:
				_stick_id = -1; move = Vector2.ZERO; _stick_look(false); knob.position = _origin() - Vector2(KNOB_D, KNOB_D) * 0.5
			elif e.index == _look_id:
				_look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == _stick_id: _stick_to(e.position)
		elif e.index == _look_id: _look += e.relative
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
		_look += e.relative
