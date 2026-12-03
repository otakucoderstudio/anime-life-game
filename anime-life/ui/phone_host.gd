extends CanvasLayer
# Working phone (n51): one portrait phone in the middle of the screen, everything happens INSIDE its screen. Status bar with a real clock (device local time),
# home screen with tappable app tiles, apps: clock + stopwatch, calculator, notes (saved to user://notes.txt), map (opens the real map), chat and camera (empty shells),
# settings (look selector from Hotaru's rich9 skins v2: accent colour only). The home pill goes home, the x in the status bar closes the phone.
const P := preload("res://ui/phone_skins.gd")
const FONT := "res://assets/fonts/NotoNaskhArabic-Regular.ttf"
const APPS := [["clock", "الساعة"], ["calc", "الحاسبة"], ["notes", "الملاحظات"], ["map", "الخريطة"], ["messages", "الرسائل"], ["chat", "الدردشة"], ["camera", "الكاميرا"], ["gallery", "المعرض"], ["calls", "الاتصال"], ["music", "الموسيقى"], ["weather", "الطقس"], ["calendar", "التقويم"], ["contacts", "جهات الاتصال"], ["settings", "الإعدادات"], ["net", "لعب محلي"]]
const WALL := preload("res://ui/phone_apps/wallpaper.gd")
var _fs := 1.0          # font scale (Settings)
var _icon_scale := 1.15 # app tile icon size (Settings); 1.15 is the bigger default Marwan asked for
var _wp_browse := ""
var _wp_page := 0
const EXTRA := preload("res://ui/phone_apps/extra_apps.gd")
var _cal_y := 0
var _cal_m := 1
const DAYS := ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
var touch: Node = null
var sub: SubViewport
var held: Node3D = null      # 3D phone in the player's hand (child of the camera)
var _quad: MeshInstance3D
var _cam: Camera3D = null
var _fov0 := 60.0
var _hold_tw: Tween = null
const SCR_M := Vector2(0.0642, 0.1472)   # screen size in metres (phone_01 catalog entry)
var mapfly: Node = null
var root: Control
var frame: Panel
var screen: Panel
var content: Control
var clock_lbl: Label
var _looks: Array = []
var _li := 0
var _accent := Color("#e86a92")
var _trial := ""   # shop trial: "Brand Name  price" of the catalog phone being tried (free)
var _trial_p: Dictionary = {}   # the catalog phone being tried
var own_id := ""   # the player's own phone (catalog id), saved in user://own_phone.cfg; "" = the default phone
var own_name := ""
var _app := "home"
var _font: Font
var _u := 1.0
var _page_clock: Label = null
var _page_date: Label = null
var _sw_lbl: Label = null
var _sw_run := false
var _sw_t := 0.0
var _calc_text := ""
var _calc_lbl: Label = null
var _notes: TextEdit = null
var _t := 0.0

func _ready() -> void:
	layer = 30; visible = false; process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load(FONT); mus.h = self
	WALL.load_cfg(self)
	_looks = P.looks()
	var cf := ConfigFile.new()
	if cf.load("user://own_phone.cfg") == OK: own_id = String(cf.get_value("phone", "id", "")); own_name = String(cf.get_value("phone", "name", "")); _accent = Color(String(cf.get_value("phone", "accent", "#e86a92")))
	if _looks.size() > 0: _apply_look()
	# the phone UI renders into a SubViewport; that texture is the screen of a 3D phone held in front of the camera (see _hold)
	sub = SubViewport.new(); sub.size = Vector2i(540, 1238); sub.render_target_update_mode = SubViewport.UPDATE_DISABLED; sub.transparent_bg = false; add_child(sub)
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_STOP; sub.add_child(root)
	frame = Panel.new(); frame.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.05, 0.06), 34)); root.add_child(frame)
	screen = Panel.new(); screen.clip_contents = true; frame.add_child(screen)

func _sb(c: Color, r: float, border := 0.0, bc := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(int(r))
	if border > 0.0: s.set_border_width_all(int(border)); s.border_color = bc
	return s

func _lbl(t: String, sz: float, col := Color.WHITE, ar := true) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", int(sz * _u * _fs)); l.add_theme_color_override("font_color", col)
	if ar: l.add_theme_font_override("font", _font); l.text_direction = Control.TEXT_DIRECTION_RTL; l.language = "ar"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _btn(t: String, sz: float, bg: Color, fg := Color.WHITE, ar := true) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", int(sz * _u * _fs)); b.add_theme_color_override("font_color", fg); b.add_theme_color_override("font_pressed_color", fg); b.add_theme_color_override("font_hover_color", fg)
	if ar: b.add_theme_font_override("font", _font); b.text_direction = Control.TEXT_DIRECTION_RTL; b.language = "ar"
	b.add_theme_stylebox_override("normal", _sb(bg, 14 * _u)); b.add_theme_stylebox_override("hover", _sb(bg.lightened(0.08), 14 * _u)); b.add_theme_stylebox_override("pressed", _sb(bg.lightened(0.25), 14 * _u))
	return b

func is_open() -> bool: return visible

func look_name() -> String: return String(_looks[_li]).trim_prefix("ui_") if _looks.size() > 0 else "default"

func _apply_look() -> void:
	var d: Dictionary = P.load_look(_looks[_li])
	if d.has("accent"): _accent = d.accent

func try_catalog(p: Dictionary) -> void:
	var u: Dictionary = p.get("ui", {})
	if u.has("accent"): _accent = Color(String(u.accent))
	_trial_p = p
	_trial = "%s %s  (trial, free)" % [p.get("brand", ""), p.get("name", "")]
	open(); open_app("home")

# "Take it": the tried phone becomes the player's own phone (free for now; buying and selling come last). Its name and accent colour are kept between sessions.
func take_trial() -> void:
	if _trial_p.is_empty(): return
	own_id = String(_trial_p.get("id", "")); own_name = String(_trial_p.get("name", ""))
	var u: Dictionary = _trial_p.get("ui", {})
	if u.has("accent"): _accent = Color(String(u.accent))
	var cf := ConfigFile.new(); cf.set_value("phone", "id", own_id); cf.set_value("phone", "name", own_name); cf.set_value("phone", "accent", "#" + _accent.to_html(false)); cf.save("user://own_phone.cfg")
	_trial = ""; _trial_p = {}
	open_app("home")

func _hold(on: bool) -> void:
	if on:
		_cam = get_viewport().get_camera_3d()
		if _cam == null: return
		if held == null:
			held = Node3D.new(); held.name = "HeldPhone"
			var path := "res://assets/phones/models/%s.glb" % (own_id if own_id != "" else "phone_01")
			if not ResourceLoader.exists(path): path = "res://assets/phones/models/phone_01.glb"
			var ps = load(path)
			if ps != null: held.add_child(ps.instantiate())
			_quad = MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = SCR_M; _quad.mesh = qm
			var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_texture = sub.get_texture(); mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_quad.material_override = mat; _quad.position = Vector3(0, 0, 0.0056); held.add_child(_quad)
		_cam.add_child(held)
		_fov0 = _cam.fov
		held.visible = true; held.position = Vector3(0.0, -0.45, -0.3); held.rotation_degrees = Vector3(-35, 0, 0)
		sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if _hold_tw != null: _hold_tw.kill()
		_hold_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_hold_tw.tween_property(held, "position", Vector3(0.0, 0.004, -0.275), 0.4)
		_hold_tw.tween_property(held, "rotation_degrees", Vector3(-14, 0, 0), 0.4)
		_hold_tw.tween_property(_cam, "fov", 36.0, 0.4)
	else:
		sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _hold_tw != null: _hold_tw.kill()
		if _cam != null and is_instance_valid(_cam): _cam.fov = _fov0
		if held != null and held.get_parent() != null: held.get_parent().remove_child(held)

# Touches on the held phone: the screen goes into the SubViewport UI (as mouse events), the status bar and the bezel drag the phone around, everything else
# (joystick, look, HUD) is left alone, so the player keeps walking with the phone open. Claimed touches are tracked by finger index.
var _claims := {}   # finger index -> "ui" or "drag"
func _raw_uv(pos: Vector2) -> Vector2:
	var o := _cam.project_ray_origin(pos); var d := _cam.project_ray_normal(pos)
	var xf := _quad.global_transform
	var n := xf.basis.z.normalized()
	var den := n.dot(d)
	if absf(den) < 0.0001: return Vector2(-9, -9)
	var t := n.dot(xf.origin - o) / den
	var loc := xf.affine_inverse() * (o + d * t)
	return Vector2(loc.x / SCR_M.x + 0.5, 0.5 - loc.y / SCR_M.y)
func kind_at(pos: Vector2) -> String:
	var uv := _raw_uv(pos)
	if uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0:
		return "drag" if (uv.y < 0.075 and uv.x < 0.78) else "ui"
	if uv.x >= -0.09 and uv.x <= 1.09 and uv.y >= -0.05 and uv.y <= 1.05: return "drag"
	return ""
func _push_mouse(pos: Vector2, pressed: bool, motion: bool, rel := Vector2.ZERO) -> void:
	var uv := _raw_uv(pos)
	var sp := uv * Vector2(sub.size)
	if motion:
		var mm := InputEventMouseMotion.new(); mm.position = sp; mm.global_position = sp; mm.relative = rel; mm.button_mask = MOUSE_BUTTON_MASK_LEFT; sub.push_input(mm, true)
	else:
		var mb := InputEventMouseButton.new(); mb.button_index = MOUSE_BUTTON_LEFT; mb.pressed = pressed; mb.position = sp; mb.global_position = sp; mb.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0; sub.push_input(mb, true)
func _phone_fits() -> bool:
	var vs := get_viewport().get_visible_rect().size
	var xf := _quad.global_transform; var mn := Vector2(1e9, 1e9); var mx := Vector2(-1e9, -1e9)
	for c in [Vector3(-0.5, -0.5, 0), Vector3(0.5, 0.5, 0)]:
		var sp := _cam.unproject_position(xf * Vector3(c.x * SCR_M.x * 1.18, c.y * SCR_M.y * 1.1, 0))
		mn = Vector2(minf(mn.x, sp.x), minf(mn.y, sp.y)); mx = Vector2(maxf(mx.x, sp.x), maxf(mx.y, sp.y))
	var m := vs * 0.01
	if mn.x < m.x or mn.y < m.y or mx.x > vs.x - m.x or mx.y > vs.y - m.y: return false
	if touch != null and "base" in touch and touch.base != null and touch.base.visible:   # keep out of the joystick
		if touch.base.get_global_rect().grow(8).intersects(Rect2(mn, mx - mn)): return false
	return true
func drag_phone(rel: Vector2) -> void:
	if held == null or _cam == null or (_hold_tw != null and _hold_tw.is_running()): return
	var vs := get_viewport().get_visible_rect().size
	var k: float = 2.0 * tan(deg_to_rad(_cam.fov) * 0.5) * absf(held.position.z) / float(vs.y)
	var old := held.position
	for step in [Vector3(rel.x * k, -rel.y * k, 0), Vector3(rel.x * k, 0, 0), Vector3(0, -rel.y * k, 0)]:   # full move, else slide along an edge
		held.position = old + step
		if _phone_fits(): return
	held.position = old
func _input(e: InputEvent) -> void:
	if not visible or held == null or _cam == null: return
	if not is_instance_valid(_cam) or not is_instance_valid(_quad):   # the camera was freed (vehicle/interior switch) while the phone was open
		close(); return
	if e is InputEventScreenTouch:
		var ix: int = e.index
		if e.pressed:
			var kd := kind_at(e.position)
			if kd == "": return
			_claims[ix] = kd
			if kd == "ui": _push_mouse(e.position, true, false)
			get_viewport().set_input_as_handled()
		elif _claims.has(ix):
			if _claims[ix] == "ui": _push_mouse(e.position, false, false)
			_claims.erase(ix); get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		var ix: int = e.index
		if not _claims.has(ix): return
		if _claims[ix] == "ui":
			var uv0 := _raw_uv(e.position); var uv1 := _raw_uv(e.position - e.relative)
			_push_mouse(e.position, true, true, (uv0 - uv1) * Vector2(sub.size))
		else: drag_phone(e.relative)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton or e is InputEventMouseMotion:
		var pos: Vector2 = e.position
		if e.device == InputEvent.DEVICE_ID_EMULATION:   # emulated from a touch: the touch path above already handled it, just keep it away from the HUD under the phone
			if kind_at(pos) != "" or not _claims.is_empty(): get_viewport().set_input_as_handled()
			return
		if e is InputEventMouseButton:
			if e.button_index != MOUSE_BUTTON_LEFT: return
			if e.pressed:
				var kd2 := kind_at(pos)
				if kd2 == "": return
				_claims[99] = kd2
				if kd2 == "ui": _push_mouse(pos, true, false)
				get_viewport().set_input_as_handled()
			elif _claims.has(99):
				if _claims[99] == "ui": _push_mouse(pos, false, false)
				_claims.erase(99); get_viewport().set_input_as_handled()
		elif _claims.has(99) and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			if _claims[99] == "ui": _push_mouse(pos, true, true, e.relative)
			else: drag_phone(e.relative)
			get_viewport().set_input_as_handled()
func screen_uv(pos: Vector2) -> Vector2:
	var uv := _raw_uv(pos)
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0: return Vector2(-1, -1)
	return uv

func open() -> void:
	if visible: return
	visible = true
	_hold(true)
	if mapfly != null: mapfly.thumb.visible = false; mapfly.finder.visible = false
	_app = "home"; _layout()

func close() -> void:
	if _trial != "" and own_name == "":
		_accent = Color("#e86a92")
	_trial = ""; _trial_p = {}
	if _notes != null: _save_notes()
	if _call_with != "":   # closing the phone mid-call ends the call and logs it (Marwan)
		_call_t = (Time.get_ticks_msec() - _call_t0) / 1000.0; end_call()
	visible = false; _photo_gen += 1
	_hold(false); _claims.clear()
	if touch != null: touch.visible = true; touch.set_process_input(true)
	if mapfly != null and not mapfly.full: mapfly.thumb.visible = true; mapfly.finder.visible = true

func _process(dt: float) -> void:
	if not visible: return
	# an in-game call from another player opens the phone on the call screen, like a phone that rings
	var npr := get_tree().root.find_child("NetPlay", true, false)
	if npr != null and npr.on and int(npr.call_req) != 0 and _app != "calls":
		open_app("calls")
	_t += dt
	if _sw_run: _sw_t += dt
	if _t >= 0.25:
		_t = 0.0; _tick()

func _now() -> Dictionary: return Time.get_datetime_dict_from_system(false)

func _hm() -> String:
	var n := _now(); return "%02d:%02d" % [n.hour, n.minute]

func _tick() -> void:
	if clock_lbl != null: clock_lbl.text = _hm()
	var n := _now()
	if _page_clock != null: _page_clock.text = "%02d:%02d:%02d" % [n.hour, n.minute, n.second]
	if _page_date != null: _page_date.text = "%s %d/%d/%d" % [DAYS[n.weekday], n.day, n.month, n.year]
	if _call_with != "": _call_t = (Time.get_ticks_msec() - _call_t0) / 1000.0
	if _call_lbl != null: _call_lbl.text = "%02d:%02d" % [int(_call_t) / 60, int(_call_t) % 60]
	if _sw_lbl != null: _sw_lbl.text = "%02d:%05.2f" % [int(_sw_t) / 60, fmod(_sw_t, 60.0)]

func _layout() -> void:
	if root == null: return
	var w := float(sub.size.x); var h := float(sub.size.y)
	frame.size = Vector2(w, h); frame.position = Vector2.ZERO
	var bz := w * 0.025
	screen.position = Vector2(bz, bz); screen.size = Vector2(w - 2.0 * bz, h - 2.0 * bz)
	screen.add_theme_stylebox_override("panel", _sb(_accent.darkened(0.82), 26))
	_u = screen.size.x / 320.0
	_build()

func _build() -> void:
	for c in screen.get_children(): c.queue_free()
	WALL.add_layer(self, screen)
	_page_clock = null; _page_date = null; _sw_lbl = null; _calc_lbl = null; _notes = null
	var sw := screen.size.x; var sh := screen.size.y
	var sbh := 34.0 * _u; var hbh := 30.0 * _u
	var bar := Control.new(); bar.position = Vector2.ZERO; bar.size = Vector2(sw, sbh); screen.add_child(bar)
	var grip := Panel.new(); grip.mouse_filter = Control.MOUSE_FILTER_IGNORE; grip.position = Vector2(sw * 0.5 - 18 * _u, 1.5 * _u); grip.size = Vector2(36 * _u, 3 * _u); grip.add_theme_stylebox_override("panel", _sb(Color(1, 1, 1, 0.55), 2 * _u)); bar.add_child(grip)   # grab bar: drag the top bar to move the phone
	clock_lbl = _lbl(_hm(), 15, Color.WHITE, false); clock_lbl.position = Vector2(sw * 0.5 - 50 * _u, 4 * _u); clock_lbl.size = Vector2(100 * _u, sbh - 6 * _u); bar.add_child(clock_lbl)
	var x := _btn("x", 14, Color(1, 1, 1, 0.12), Color.WHITE, false); x.position = Vector2(sw - 36 * _u, 5 * _u); x.size = Vector2(28 * _u, 24 * _u); x.pressed.connect(close); bar.add_child(x)
	var batt := _lbl("100%", 11, Color(1, 1, 1, 0.8), false); batt.position = Vector2(10 * _u, 4 * _u); batt.size = Vector2(60 * _u, sbh - 6 * _u); bar.add_child(batt)
	content = Control.new(); content.position = Vector2(0, sbh); content.size = Vector2(sw, sh - sbh - hbh); screen.add_child(content)
	var pill := _btn("", 1, Color(1, 1, 1, 0.55)); pill.position = Vector2(sw * 0.5 - 45 * _u, sh - hbh + 9 * _u); pill.size = Vector2(90 * _u, 8 * _u)
	pill.add_theme_stylebox_override("normal", _sb(Color(1, 1, 1, 0.55), 4 * _u)); pill.add_theme_stylebox_override("pressed", _sb(Color.WHITE, 4 * _u)); pill.pressed.connect(func(): open_app("home")); screen.add_child(pill)
	var hit := Button.new(); hit.flat = true; hit.focus_mode = Control.FOCUS_NONE; hit.position = Vector2(sw * 0.25, sh - hbh); hit.size = Vector2(sw * 0.5, hbh); hit.pressed.connect(func(): open_app("home")); screen.add_child(hit)
	open_app(_app)

func open_app(a: String) -> void:
	if _notes != null: _save_notes()
	_app = a
	for c in content.get_children(): c.queue_free()
	_page_clock = null; _page_date = null; _sw_lbl = null; _calc_lbl = null; _notes = null
	var cw := content.size.x; var ch := content.size.y
	if a == "home": _home(cw, ch)
	elif a == "clock": _clock(cw, ch)
	elif a == "calc": _calc(cw, ch)
	elif a == "notes": _notes_app(cw, ch)
	elif a == "map": _map(cw, ch)
	elif a == "settings": _settings(cw, ch)
	elif a == "camera": _camera(cw, ch)
	elif a == "messages" or a == "chat": _threads(a, cw, ch)
	elif a == "gallery": _gallery(cw, ch)
	elif a == "calls": _calls(cw, ch)
	elif a == "music": mus.build(cw, ch)
	elif a == "weather": EXTRA.weather(self, cw, ch)
	elif a == "calendar": EXTRA.calendar(self, cw, ch)
	elif a == "contacts": EXTRA.contacts(self, cw, ch)
	elif a == "net": NET.build(self, cw, ch)
	else: _shell(a, cw, ch)
	_tick()

func _home(cw: float, ch: float) -> void:
	_page_clock = _lbl("", 44, Color.WHITE, false); _page_clock.position = Vector2(0, 8 * _u); _page_clock.size = Vector2(cw, 56 * _u); content.add_child(_page_clock)
	_page_date = _lbl("", 15, Color(1, 1, 1, 0.8)); _page_date.position = Vector2(0, 62 * _u); _page_date.size = Vector2(cw, 24 * _u); content.add_child(_page_date)
	if _trial != "":
		var tl0 := _lbl(_trial, 12, Color(1, 1, 1, 0.9), false); tl0.position = Vector2(0, 86 * _u); tl0.size = Vector2(cw, 20 * _u); content.add_child(tl0)
		var tk := _btn("Take it (free)", 13, _accent.darkened(0.2), Color.WHITE, false); tk.position = Vector2(cw * 0.25, ch - 44 * _u); tk.size = Vector2(cw * 0.5, 36 * _u); tk.pressed.connect(take_trial); content.add_child(tk)
	elif own_name != "":
		var tl1 := _lbl(own_name, 12, Color(1, 1, 1, 0.8), false); tl1.position = Vector2(0, 86 * _u); tl1.size = Vector2(cw, 20 * _u); content.add_child(tl1)
	var np := get_tree().root.find_child("NetPlay", true, false)
	var pend: bool = np != null and np.on and not np.req_in.is_empty()
	var cols := 3; var m := 14.0 * _u; var tw := (cw - m * (cols + 1)) / cols; var th := tw * 1.05
	var top := 110.0 * _u
	for i in APPS.size():
		var r := i / cols; var c := i % cols
		var lbl_txt: String = APPS[i][1]
		if String(APPS[i][0]) == "net" and pend: lbl_txt = "لعب محلي (طلب)"
		var b := _btn(lbl_txt, 12, _accent.darkened(0.45))
		b.add_theme_stylebox_override("normal", _sb(_accent.darkened(0.45), 18 * _u, 2 * _u, _accent)); b.add_theme_stylebox_override("hover", _sb(_accent.darkened(0.35), 18 * _u, 2 * _u, _accent)); b.add_theme_stylebox_override("pressed", _sb(_accent, 18 * _u, 2 * _u, Color.WHITE))
		b.position = Vector2(m + c * (tw + m), top + r * (th + m)); b.size = Vector2(tw, th)
		var id: String = APPS[i][0]; b.pressed.connect(func(): open_app(id)); content.add_child(b)
		var ip := "res://assets/ui/phone_icons/icon_%s.png" % ("calculator" if id == "calc" else id)
		if ResourceLoader.exists(ip):   # Hotaru icon set: the icon is the tile art, the Arabic label stays under it
			b.text = ""; b.add_theme_stylebox_override("normal", _sb(Color(0, 0, 0, 0), 18 * _u)); b.add_theme_stylebox_override("hover", _sb(Color(1, 1, 1, 0.08), 18 * _u)); b.add_theme_stylebox_override("pressed", _sb(Color(1, 1, 1, 0.18), 18 * _u))
			var tr := TextureRect.new(); tr.texture = load(ip); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var isz := minf(tw - 4 * _u, tw * 0.8 * _icon_scale); tr.position = Vector2((tw - isz) * 0.5, 2 * _u); tr.size = Vector2(isz, isz); b.add_child(tr)
			var tl := _lbl(lbl_txt, 12, Color.WHITE); tl.mouse_filter = Control.MOUSE_FILTER_IGNORE; tl.position = Vector2(0, isz + 2 * _u); tl.size = Vector2(tw, th - isz - 2 * _u); tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; b.add_child(tl)

func _title(t: String, cw: float) -> void:
	var l := _lbl(t, 20, Color.WHITE); l.position = Vector2(0, 4 * _u); l.size = Vector2(cw, 34 * _u); content.add_child(l)

func _clock(cw: float, ch: float) -> void:
	_title("الساعة", cw)
	_page_clock = _lbl("", 46, Color.WHITE, false); _page_clock.position = Vector2(0, 50 * _u); _page_clock.size = Vector2(cw, 64 * _u); content.add_child(_page_clock)
	_page_date = _lbl("", 16, Color(1, 1, 1, 0.85)); _page_date.position = Vector2(0, 114 * _u); _page_date.size = Vector2(cw, 26 * _u); content.add_child(_page_date)
	var n := _lbl("مؤقت", 14, _accent.lightened(0.3)); n.position = Vector2(0, 170 * _u); n.size = Vector2(cw, 24 * _u); content.add_child(n)
	_sw_lbl = _lbl("", 34, Color.WHITE, false); _sw_lbl.position = Vector2(0, 196 * _u); _sw_lbl.size = Vector2(cw, 50 * _u); content.add_child(_sw_lbl)
	var go := _btn("إيقاف" if _sw_run else "ابدأ", 16, _accent); go.position = Vector2(cw * 0.1, 262 * _u); go.size = Vector2(cw * 0.38, 44 * _u)
	go.pressed.connect(func(): _sw_run = not _sw_run; go.text = "إيقاف" if _sw_run else "ابدأ"); content.add_child(go)
	var rs := _btn("صفر", 16, Color(1, 1, 1, 0.15)); rs.position = Vector2(cw * 0.52, 262 * _u); rs.size = Vector2(cw * 0.38, 44 * _u)
	rs.pressed.connect(func(): _sw_run = false; _sw_t = 0.0; go.text = "ابدأ"; _tick()); content.add_child(rs)

func _calc(cw: float, ch: float) -> void:
	_calc_lbl = _lbl(_calc_text if _calc_text != "" else "0", 30, Color.WHITE, false); _calc_lbl.position = Vector2(8 * _u, 10 * _u); _calc_lbl.size = Vector2(cw - 16 * _u, 56 * _u)
	_calc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; content.add_child(_calc_lbl)
	var keys := ["C", "(", ")", "/", "7", "8", "9", "*", "4", "5", "6", "-", "1", "2", "3", "+", "0", ".", "<", "="]
	var m := 8.0 * _u; var bw := (cw - m * 5) / 4.0; var bh := minf(44.0 * _u, (ch - 76.0 * _u - m * 5) / 5.0)
	for i in keys.size():
		var k: String = keys[i]; var op := k in ["/", "*", "-", "+", "="]
		var b := _btn(k, 18, _accent if op else Color(1, 1, 1, 0.14), Color.WHITE, false)
		b.position = Vector2(m + (i % 4) * (bw + m), 72 * _u + (i / 4) * (bh + m)); b.size = Vector2(bw, bh)
		b.pressed.connect(func(): _calc_key(k)); content.add_child(b)

func _calc_key(k: String) -> void:
	if k == "C": _calc_text = ""
	elif k == "<": _calc_text = _calc_text.substr(0, _calc_text.length() - 1)
	elif k == "=":
		var e := Expression.new()
		if e.parse(_calc_text) == OK:
			var v = e.execute([], null, false)
			if not e.has_execute_failed() and (v is float or v is int): _calc_text = str(snappedf(float(v), 0.000001)).trim_suffix(".0")
			else: _calc_text = ""
		else: _calc_text = ""
	elif _calc_text.length() < 18: _calc_text += k
	_calc_lbl.text = _calc_text if _calc_text != "" else "0"

func _notes_app(cw: float, ch: float) -> void:
	_title("الملاحظات", cw)
	_notes = TextEdit.new(); _notes.position = Vector2(10 * _u, 44 * _u); _notes.size = Vector2(cw - 20 * _u, ch - 54 * _u)
	_notes.add_theme_font_size_override("font_size", int(15 * _u)); _notes.add_theme_font_override("font", _font); _notes.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_notes.add_theme_stylebox_override("normal", _sb(Color(1, 1, 1, 0.1), 12 * _u)); _notes.add_theme_stylebox_override("focus", _sb(Color(1, 1, 1, 0.14), 12 * _u))
	_notes.placeholder_text = "اكتب هنا"
	if FileAccess.file_exists("user://notes.txt"): _notes.text = FileAccess.get_file_as_string("user://notes.txt")
	content.add_child(_notes)

func _save_notes() -> void:
	var f := FileAccess.open("user://notes.txt", FileAccess.WRITE)
	if f != null: f.store_string(_notes.text)

func _map(cw: float, ch: float) -> void:
	_title("الخريطة", cw)
	if mapfly != null: mapfly.build_in(content, Vector2(cw, ch), _u, _accent, _font, close)

func _settings(cw: float, ch: float) -> void:
	if _wp_browse != "": WALL.browser(self, cw, ch); return
	_title("الإعدادات", cw)
	var n := _lbl("شكل الهاتف", 14, Color(1, 1, 1, 0.8)); n.position = Vector2(0, 60 * _u); n.size = Vector2(cw, 24 * _u); content.add_child(n)
	var nm := _lbl(look_name(), 16, Color.WHITE, false); nm.position = Vector2(0, 100 * _u); nm.size = Vector2(cw, 30 * _u); content.add_child(nm)
	for d in [-1, 1]:
		var b := _btn(">" if d > 0 else "<", 20, _accent, Color.WHITE, false); b.position = Vector2(cw * (0.7 if d > 0 else 0.1), 140 * _u); b.size = Vector2(cw * 0.2, 44 * _u)
		b.pressed.connect(func():
			if _looks.size() == 0: return
			_li = (_li + d + _looks.size()) % _looks.size(); _apply_look(); _layout()
			_app = "settings"; open_app("settings")); content.add_child(b)

	# graphics quality: the same tiers as the Quality button (Economy, Balanced, High), now inside the phone
	var ql := _lbl("جودة الرسوم", 14, Color(1, 1, 1, 0.8)); ql.position = Vector2(0, 214 * _u); ql.size = Vector2(cw, 24 * _u); content.add_child(ql)
	var qn := _lbl("", 16, Color.WHITE, false); qn.position = Vector2(0, 250 * _u); qn.size = Vector2(cw, 30 * _u); content.add_child(qn)
	var qd := _lbl("", 11, Color(1, 1, 1, 0.7), false); qd.position = Vector2(8 * _u, 296 * _u); qd.size = Vector2(cw - 16 * _u, 60 * _u); qd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; content.add_child(qd)
	var refresh := func():
		var c: Dictionary = Quality.cfg()
		qn.text = String(c.name)
		qd.text = "Shadows %s | View %d m | Outline %s | Resolution %s" % ["on" if c.shadows else "off", int(c.draw_dist), "on" if c.outline else "off", ("%dp" % int(c.render_h)) if int(c.render_h) > 0 else "native"]
		if int(c.get("msaa", 0)) > 0: qd.text += " | MSAA %dx| Shadow map %d" % [int(c.msaa), int(c.get("shadow_size", 2048))]
	refresh.call()
	for d in [-1, 1]:
		var qb := _btn(">" if d > 0 else "<", 20, _accent, Color.WHITE, false); qb.position = Vector2(cw * (0.7 if d > 0 else 0.1), 244 * _u); qb.size = Vector2(cw * 0.2, 44 * _u)
		qb.pressed.connect(func():
			Quality.set_tier((Quality.tier + d + Quality.CYCLE) % Quality.CYCLE); refresh.call()); content.add_child(qb)
	WALL.rows(self, cw, 372 * _u)   # font size + wallpaper (ui/phone_apps/wallpaper.gd)

# Camera + Gallery apps live in ui/phone_apps/camera.gd; the state they read stays here.
var _cam_prev: TextureRect = null
var _photo_gen := 0
var _gal_view := ""
func photo_files() -> Array: return CAM.files()
func _show_photo(f: String) -> void: CAM.show(self, f)
func take_photo() -> String: return await CAM.take(self)
func _camera(cw: float, ch: float) -> void: CAM.build(self, cw, ch)
func _gallery(cw: float, ch: float) -> void: CAM.gallery(self, cw, ch)
# Messages (private threads) and Chat (group). Offline: tap a quick reply, the contact answers, everything is saved in user://chat_<app>.json.
const THREADS := {
	"messages": [["mama", "ماما", ["مرحبا يا حبيبي، لا تتأخر الليلة.", "حاضر يا ماما", "أنا في الطريق", "هل أحتاج شيئا من السوق؟"], ["تمام، انتبه لنفسك.", "حسنا، سأحضّر العشاء.", "أحضر خبزا من المخبز من فضلك."]],
		["yuki", "يوكي", ["هل ستأتي إلى المدرسة غدا؟", "أكيد", "لا أظن", "ما رأيك أن نلتقي في المقهى؟"], ["رائع، نلتقي عند البوابة!", "أوه، سأخبرك بالدروس.", "فكرة ممتازة، الساعة الخامسة."]],
		["shop", "المتجر", ["طلبك جاهز للاستلام.", "شكرا", "متى تغلقون؟", "هل لديكم هواتف جديدة؟"], ["على الرحب والسعة.", "نغلق الساعة العاشرة مساء.", "نعم، تفضل بزيارتنا."]]],
	"chat": [["class", "شلة المدرسة", ["يوكي: من سيذاكر معنا اليوم؟", "أنا معكم", "اليوم لا أستطيع", "من يريد الذهاب إلى الملعب؟"], ["هاروكا: ممتاز، نبدأ بعد الحصة.", "ريو: خسارة، غدا إن شاء الله.", "يوكي: الملعب! سأحضر الكرة."]]]
}
var _th_view := ""
var _net_ip := ""     # address typed in the local play panel; the panel rebuilds, the text stays
var _net_kb := false  # the in-phone number pad is open
var _net_fail := false # the panel was already redrawn once for the join failure
var _net_sig := ""     # what the local play panel last drew, so a request from a friend can redraw it
func _th_file(a: String) -> String: return "user://chat_%s.json" % a
func _th_load(a: String) -> Dictionary:
	if FileAccess.file_exists(_th_file(a)):
		var d = JSON.parse_string(FileAccess.get_file_as_string(_th_file(a)))
		if d is Dictionary: return d
	return {}
func _th_save(a: String, d: Dictionary) -> void:
	var f := FileAccess.open(_th_file(a), FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(d))
func _th_msgs(a: String, t: Array, d: Dictionary) -> Array:
	if d.has(t[0]): return d[t[0]]
	return [["them", String(t[2][0])]]
func reply_thread(a: String, tid: String, opt: int) -> void:
	for t in THREADS[a]:
		if t[0] != tid: continue
		var d := _th_load(a); var m: Array = _th_msgs(a, t, d)
		m.append(["me", String(t[2][1 + opt])]); m.append(["them", String(t[3][opt % t[3].size()])])
		d[tid] = m; _th_save(a, d)
	open_app(a)
func _threads(a: String, cw: float, ch: float) -> void:
	if not _th_view.begins_with("chat:"): _title("الرسائل" if a == "messages" else "الدردشة", cw)   # the session views draw their own title
	var d := _th_load(a)
	var y := 52.0 * _u
	if _th_view != "" and not _th_view.begins_with(a + ":"): _th_view = ""
	if _th_view == "":
		# players in the session: a quick chat with phrases and emoji, the emoji showing over the sender's head
		var npr = get_tree().root.find_child("NetPlay", true, false)
		if a == "chat" and npr != null and npr.on:
			var last: String = "قل سلام أو إيموجي"
			if npr.chat_log.size() > 0:
				var e: Dictionary = npr.chat_log[npr.chat_log.size() - 1]
				last = "%s: %s" % [npr.player_name(int(e["who"])), String(e["text"])]
			var sb := _btn("لاعبون في الجلسة (%d)\n%s" % [npr.avatars.size(), last], 13, Color(0.20, 0.42, 0.62)); sb.position = Vector2(10 * _u, y); sb.size = Vector2(cw - 20 * _u, 62 * _u)
			sb.pressed.connect(func(): _th_view = "chat:net"; open_app("chat")); content.add_child(sb); y += 70 * _u
		for t in THREADS[a]:
			var m: Array = _th_msgs(a, t, d)
			var b := _btn(String(t[1]) + "\n" + String(m[m.size() - 1][1]), 13, Color(1, 1, 1, 0.1)); b.position = Vector2(10 * _u, y); b.size = Vector2(cw - 20 * _u, 62 * _u)
			var tid: String = t[0]
			b.pressed.connect(func(): _th_view = a + ":" + tid; open_app(a)); content.add_child(b); y += 70 * _u
		return
	var tid2 := _th_view.get_slice(":", 1)
	if tid2 == "net": _net_chat(cw, ch); return
	if tid2 == "type": _net_type(cw, ch); return
	for t in THREADS[a]:
		if t[0] != tid2: continue
		var back := _btn("<", 16, Color(1, 1, 1, 0.12), Color.WHITE, false); back.position = Vector2(8 * _u, 8 * _u); back.size = Vector2(36 * _u, 30 * _u)
		back.pressed.connect(func(): _th_view = ""; open_app(a)); content.add_child(back)
		var nl := _lbl(String(t[1]), 15, Color.WHITE); nl.position = Vector2(48 * _u, 8 * _u); nl.size = Vector2(cw - 96 * _u, 30 * _u); content.add_child(nl)
		var m: Array = _th_msgs(a, t, d)
		var shown: Array = m.slice(maxi(0, m.size() - 6))
		var yy := 52.0 * _u
		for e in shown:
			var me: bool = e[0] == "me"
			var bl := _lbl(String(e[1]), 12, Color.WHITE if me else Color(1, 1, 1, 0.92)); bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var bw := cw * 0.72
			var pn := Panel.new(); pn.add_theme_stylebox_override("panel", _sb(_accent.darkened(0.2) if me else Color(1, 1, 1, 0.14), 12 * _u))
			pn.size = Vector2(bw, 42 * _u); pn.position = Vector2(cw - bw - 8 * _u if me else 8 * _u, yy); content.add_child(pn)
			bl.position = pn.position + Vector2(6 * _u, 2 * _u); bl.size = Vector2(bw - 12 * _u, 38 * _u); content.add_child(bl); yy += 48 * _u
		var ry := ch - 3 * 40 * _u - 6 * _u
		for i in 3:
			var q := _btn(String(t[2][1 + i]), 12, _accent.darkened(0.1)); q.position = Vector2(10 * _u, ry + i * 40 * _u); q.size = Vector2(cw - 20 * _u, 34 * _u)
			var oi := i; var tt: String = t[0]
			q.pressed.connect(func(): reply_thread(a, tt, oi)); content.add_child(q)

# Session chat: the players connected right now. Quick phrases and emoji, nothing typed with a keyboard,
# so it works with one hand. Each line also appears over the sender's head in the world for a few seconds.
const NET_PHRASES := ["سلام", "تعال هنا", "استنى شوية", "شكرا", "هههه", "يلا نمشي"]
# free typing on the phone's own keyboard, the same idea as the number pad for the host address:
# no dependence on the Android IME, which has not been tested on Marwan's phone. Arabic layout, RTL.
const AR_ROWS := [["ض", "ص", "ث", "ق", "ف", "غ", "ع", "ه", "خ", "ح", "ج", "د"],
	["ش", "س", "ي", "ب", "ل", "ا", "ت", "ن", "م", "ك", "ط"],
	["ئ", "ء", "ؤ", "ر", "لا", "ى", "ة", "و", "ز", "ظ"]]
var _say_txt := ""
const NET_EMOJI := ["grin", "laugh", "heart", "thumbs", "wow", "sad", "wave"]   # Hotaru's coloured set
func _net_chat(cw: float, ch: float) -> void:
	var net = get_tree().root.find_child("NetPlay", true, false)
	_title("لاعبون في الجلسة", cw)
	var back := _btn("<", 16, Color(1, 1, 1, 0.12), Color.WHITE, false); back.position = Vector2(8 * _u, 8 * _u); back.size = Vector2(36 * _u, 30 * _u)
	back.pressed.connect(func(): _th_view = ""; open_app("chat")); content.add_child(back)
	if net == null or not net.on:
		var off := _lbl("لست في جلسة. افتح لعب محلي واستضف أو انضم.", 12, Color(1, 1, 1, 0.7)); off.position = Vector2(10 * _u, 52 * _u); off.size = Vector2(cw - 20 * _u, 60 * _u); off.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; content.add_child(off)
		return
	var ry: float = ch - 4 * 40 * _u - 6 * _u
	var log: Array = net.chat_log.slice(maxi(0, net.chat_log.size() - 6))
	var yy := 52.0 * _u
	if log.is_empty():
		var hint := _lbl("لا رسائل بعد. اضغط سلام أو إيموجي، ويظهر فوق رأسك للاعبين.", 12, Color(1, 1, 1, 0.6)); hint.position = Vector2(10 * _u, yy); hint.size = Vector2(cw - 20 * _u, 60 * _u); hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; content.add_child(hint)
	for e in log:
		var me: bool = int(e["who"]) == multiplayer.get_unique_id()
		var txt: String = String(e["text"])
		var em: String = net.emoji_of(txt)
		var line: String = txt if me else "%s: %s" % [net.player_name(int(e["who"])), txt]
		if em != "": line = "" if me else "%s:" % net.player_name(int(e["who"]))
		var bl := _lbl(line, 12, Color.WHITE if me else Color(1, 1, 1, 0.92)); bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var bw := cw * 0.72
		var pn := Panel.new(); pn.add_theme_stylebox_override("panel", _sb(_accent.darkened(0.2) if me else Color(1, 1, 1, 0.14), 12 * _u))
		pn.size = Vector2(bw, 42 * _u); pn.position = Vector2(cw - bw - 8 * _u if me else 8 * _u, yy); content.add_child(pn)
		bl.position = pn.position + Vector2(6 * _u, 2 * _u); bl.size = Vector2(bw - 12 * _u, 38 * _u); content.add_child(bl)
		if em != "" and net.emoji_tex.has(em):   # the coloured emoji picture, at text height inside the bubble
			var tr := TextureRect.new(); tr.texture = net.emoji_tex[em]; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.size = Vector2(34 * _u, 34 * _u); tr.position = pn.position + Vector2(6 * _u, 4 * _u); content.add_child(tr)
		yy += 48 * _u
	for i in NET_PHRASES.size():
		var ph: String = NET_PHRASES[i]
		var q := _btn(ph, 12, _accent.darkened(0.1)); q.position = Vector2(10 * _u + (i % 2) * ((cw - 20 * _u) * 0.5 + 2 * _u), ry + (i / 2) * 40 * _u); q.size = Vector2((cw - 24 * _u) * 0.5, 34 * _u)
		q.pressed.connect(func(): net.say(ph); open_app("chat")); content.add_child(q)
	# free typing: the on-screen keyboard, no system IME needed
	var tw := _btn("كتابة حرة", 12, Color(1, 1, 1, 0.16)); tw.position = Vector2(cw * 0.5 - (cw * 0.26) * 0.5, ry - 36 * _u); tw.size = Vector2(cw * 0.26, 30 * _u)
	tw.pressed.connect(func(): _th_view = "chat:type"; open_app("chat")); content.add_child(tw)
	# shared emotes: both phones see the wave or the dance, so a friend can answer one back
	var wv := _btn("تلويح", 12, Color(0.48, 0.36, 0.62)); wv.position = Vector2(10 * _u, ry - 36 * _u); wv.size = Vector2(cw * 0.22, 30 * _u)
	wv.pressed.connect(func(): if net != null: net.emote("wave"); open_app("chat")); content.add_child(wv)
	var dn := _btn("رقص", 12, Color(0.48, 0.36, 0.62)); dn.position = Vector2(cw - 10 * _u - cw * 0.22, ry - 36 * _u); dn.size = Vector2(cw * 0.22, 30 * _u)
	dn.pressed.connect(func(): if net != null: net.emote("dance"); open_app("chat")); content.add_child(dn)
	var ey: float = ry + 3 * 40 * _u + 4 * _u
	for i in NET_EMOJI.size():
		var em: String = NET_EMOJI[i]
		var eb := _btn("", 20, Color(1, 1, 1, 0.12), Color.WHITE, false); eb.position = Vector2(10 * _u + i * ((cw - 20 * _u) / 7.0), ey); eb.size = Vector2((cw - 20 * _u) / 7.0 - 4 * _u, 38 * _u)
		if net.emoji_tex.has(em):
			eb.icon = net.emoji_tex[em]; eb.expand_icon = true; eb.add_theme_constant_override("icon_max_width", int(30 * _u))
		eb.pressed.connect(func(): net.say_emoji(em); open_app("chat")); content.add_child(eb)

# Free typing: the message is written on the phone's own keyboard and sent when the player taps إرسال.
func _net_type(cw: float, ch: float) -> void:
	var net = get_tree().root.find_child("NetPlay", true, false)
	_title("اكتب رسالة", cw)
	var back := _btn("<", 16, Color(1, 1, 1, 0.12), Color.WHITE, false); back.position = Vector2(8 * _u, 8 * _u); back.size = Vector2(36 * _u, 30 * _u)
	back.pressed.connect(func(): _th_view = "chat:net"; open_app("chat")); content.add_child(back)
	# what has been typed so far
	var box := Panel.new(); box.position = Vector2(10 * _u, 52 * _u); box.size = Vector2(cw - 20 * _u, 56 * _u); box.add_theme_stylebox_override("panel", _sb(Color(1, 1, 1, 0.1), 12 * _u)); content.add_child(box)
	var shown: String = _say_txt if _say_txt != "" else "اكتب هنا…"
	var tl := _lbl(shown, 15, Color.WHITE if _say_txt != "" else Color(1, 1, 1, 0.45)); tl.position = Vector2(8 * _u, 4 * _u); tl.size = Vector2(cw - 36 * _u, 48 * _u)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tl.text_direction = Control.TEXT_DIRECTION_RTL; box.add_child(tl)
	# the keys: laid out from the bottom up like a real keyboard, so they fit whatever the phone screen height is
	var kw := (cw - 12 * _u) / 12.0
	var kh := 44.0 * _u
	var gap := 6.0 * _u
	var y := ch - 22 * _u - kh
	var sd := _btn("إرسال", 16, Color(0.20, 0.55, 0.32)); sd.position = Vector2(cw * 0.12, y); sd.size = Vector2(cw * 0.76, kh + 4 * _u)
	sd.pressed.connect(func():
		var t: String = _say_txt.strip_edges()
		_say_txt = ""
		if t != "" and net != null: net.say(t)
		_th_view = "chat:net"; open_app("chat")); content.add_child(sd)
	y -= kh + gap
	var sp := _btn("مسافة", 15, Color(1, 1, 1, 0.12)); sp.position = Vector2(cw * 0.12, y); sp.size = Vector2(cw * 0.76, kh)
	sp.pressed.connect(func(): _type_key(" ")); content.add_child(sp)
	y -= kh + gap
	var extra := ["أ", "إ", "آ", "؟", "،", "!", "حذف"]
	for i in extra.size():
		var ch3: String = extra[i]
		var eb := _btn(ch3, 15 if ch3 != "حذف" else 14, Color(0.8, 0.2, 0.25) if ch3 == "حذف" else Color(1, 1, 1, 0.12), Color.WHITE, false)
		eb.position = Vector2(6 * _u + i * kw, y); eb.size = Vector2(kw - 3, kh)
		eb.pressed.connect(func(): _type_key(ch3)); content.add_child(eb)
	for r in range(AR_ROWS.size() - 1, -1, -1):
		var row: Array = AR_ROWS[r]
		y -= kh + gap
		for i in row.size():
			var ch2: String = String(row[i])
			var kb := _btn(ch2, 17, Color(1, 1, 1, 0.12), Color.WHITE, false)
			kb.position = Vector2(6 * _u + i * kw, y); kb.size = Vector2(kw - 3, kh)
			kb.pressed.connect(func(): _type_key(ch2)); content.add_child(kb)

func _type_key(k: String) -> void:
	if k == "حذف": _say_txt = _say_txt.substr(0, maxi(0, _say_txt.length() - 1))
	elif _say_txt.length() < 90: _say_txt += k
	open_app("chat")

# Calls: contacts (same people as Messages), a fake call screen with a running timer, a saved call log (user://calls.json). Offline, no real calls.
var _call_with := ""
var _call_t := 0.0
var _call_t0 := 0
var _call_lbl: Label = null
func _call_log() -> Array: return CALLS.call_log(self)
func end_call() -> void: CALLS.end(self)
func _calls(cw: float, ch: float) -> void: CALLS.build(self, cw, ch, THREADS["messages"])

# Music: the player picks a folder on the phone (folder browser inside the phone screen), the app lists its mp3/ogg files and plays them.
# Android needs READ_MEDIA_AUDIO (declared in export_presets.cfg, asked when the app opens). Formats Godot 4.3 can decode at runtime: mp3 and ogg vorbis (not m4a, flac, wav, aac).
const MUSIC := preload("res://ui/phone_apps/music.gd")
const NET := preload("res://ui/phone_apps/netplay.gd")
const CALLS := preload("res://ui/phone_apps/calls.gd")
const CAM := preload("res://ui/phone_apps/camera.gd")
var mus := MUSIC.new()   # music app module (ui/phone_apps/music.gd)
func music_tracks() -> Array: return mus.music_tracks()
func music_play() -> void: mus.music_play()
func music_toggle() -> void: mus.music_toggle()
func music_step(d: int, keep: bool) -> void: mus.music_step(d, keep)
func music_choose(path: String) -> void: mus.music_choose(path)

func _shell(a: String, cw: float, ch: float) -> void:
	var nm := ""
	for p in APPS: if p[0] == a: nm = p[1]
	_title(nm, cw)
	var t := _lbl("لا توجد رسائل بعد" if a == "chat" else "قريباً", 18, Color(1, 1, 1, 0.7)); t.position = Vector2(0, ch * 0.4); t.size = Vector2(cw, 40 * _u); content.add_child(t)
