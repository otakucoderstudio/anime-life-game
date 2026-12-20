extends CanvasLayer
# Working phone (n51): one portrait phone in the middle of the screen, everything happens INSIDE its screen. Status bar with a real clock (device local time),
# home screen with tappable app tiles, apps: clock + stopwatch, calculator, notes (saved to user://notes.txt), map (opens the real map), chat and camera (empty shells),
# settings (look selector from Hotaru's rich9 skins v2: accent colour only). The home pill goes home, the x in the status bar closes the phone.
const P := preload("res://ui/phone_skins.gd")
const FONT := "res://assets/fonts/Cairo.ttf"   # Cairo: the game UI font (project.godot), so the phone matches the HUD
const APPS := [["clock", "الساعة"], ["calc", "الحاسبة"], ["notes", "الملاحظات"], ["map", "الخريطة"], ["messages", "الرسائل"], ["chat", "الدردشة"], ["camera", "الكاميرا"], ["gallery", "المعرض"], ["calls", "الاتصال"], ["music", "الموسيقى"], ["weather", "الطقس"], ["calendar", "التقويم"], ["contacts", "جهات الاتصال"], ["settings", "الإعدادات"], ["net", "لعب محلي"], ["dev", "المطورون"]]
const WALL := preload("res://ui/phone_apps/wallpaper.gd")
var _fs := 1.0          # font scale (Settings)
var _icon_scale := 1.15 # app tile icon size (Settings); 1.15 is the bigger default Marwan asked for
var _wp_browse := ""
var _wp_page := 0
const EXTRA := preload("res://ui/phone_apps/extra_apps.gd")
const BASIC := preload("res://ui/phone_apps/basic_apps.gd")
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
var _notes_save_t := 0.0   # notes save debounce: the text is written while typing, so closing the app never loses it
func notes_changed() -> void: _notes_save_t = 0.8
var _t := 0.0
var _net_node: Node = null   # the world's NetPlay node, looked up once instead of every frame

func _ready() -> void:
	layer = 30; visible = false; process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load(FONT); mus.h = self
	WALL.load_cfg(self)
	_looks = P.looks()
	var cf := ConfigFile.new()
	var saved_accent := ""
	if cf.load("user://own_phone.cfg") == OK:
		own_id = String(cf.get_value("phone", "id", "")); own_name = String(cf.get_value("phone", "name", ""))
		saved_accent = String(cf.get_value("phone", "accent", ""))
		if saved_accent != "": _accent = Color(saved_accent)
	if _looks.size() > 0: _apply_look()
	# the accent of a phone taken from the shop wins over the skin's own accent, so the phone you chose looks the same next launch
	if saved_accent != "": _accent = Color(saved_accent)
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

# "Take it": the tried phone becomes the player's own phone, and it is PAID FOR out of the balance the job fills. The price
# is the catalogue's own (design's number); the wallet refuses when it cannot cover it, and says so.
var mission: Node = null   # world/mission.gd, set by main after the mission exists
func take_trial() -> void:
	if _trial_p.is_empty(): return
	if mission != null and mission.has_method("buy") and not mission.buy(_trial_p): return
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

# Android: a paused app can be killed without close() ever running, so save the note in progress.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if _notes != null and is_instance_valid(_notes): BASIC.save_notes(self)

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
	if _notes != null: BASIC.save_notes(self)
	if _call_with != "":   # closing the phone mid-call ends the call and logs it (Marwan)
		_call_t = (Time.get_ticks_msec() - _call_t0) / 1000.0; end_call()
	visible = false; _photo_gen += 1
	_hold(false); _claims.clear()
	if touch != null: touch.visible = true; touch.set_process_input(true)
	if mapfly != null and not mapfly.full: mapfly.thumb.visible = true; mapfly.finder.visible = true

func _process(dt: float) -> void:
	if _sw_run: _sw_t += dt   # the stopwatch keeps time while the phone is closed (process_mode is ALWAYS)
	if not visible: return
	# an in-game call from another player opens the phone on the call screen, like a phone that rings
	if _net_node == null or not is_instance_valid(_net_node): _net_node = get_tree().root.find_child("NetPlay", true, false)
	var npr = _net_node
	if npr != null and npr.on and int(npr.call_req) != 0 and _app != "calls":
		open_app("calls")
	_t += dt
	if _t >= 0.25:
		_t = 0.0; _tick()

# THE PHONE TELLS THE TIME OF THE TOWN, NOT OF THE DEVICE. It used to read the system clock, so the phone said 16:05 while
# the street outside was wherever world/daynight.gd's own hour had got to - two clocks in one game, and the phone was the
# one a player would believe. The date still comes from the device; the hour, minute and second come from the world clock,
# which runs at hour_seconds (60 real seconds) per game hour.
var daynight: Node = null

func _now() -> Dictionary:
	var d := Time.get_datetime_dict_from_system(false)
	if daynight != null:
		var h := fposmod(float(daynight.hour), 24.0)
		d["hour"] = int(floor(h))
		d["minute"] = int(floor(fposmod(h, 1.0) * 60.0))
		d["second"] = int(floor(fposmod(h * 3600.0, 60.0)))
	return d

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
	if _notes_save_t > 0.0:
		_notes_save_t -= 0.25
		if _notes_save_t <= 0.0 and _notes != null and is_instance_valid(_notes): BASIC.save_notes(self)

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
	if _notes != null: BASIC.save_notes(self)
	_app = a
	for c in content.get_children(): c.queue_free()
	_page_clock = null; _page_date = null; _sw_lbl = null; _calc_lbl = null; _notes = null
	var cw := content.size.x; var ch := content.size.y
	if a == "home": _home(cw, ch)
	elif a == "clock": BASIC.clock(self, cw, ch)
	elif a == "calc": BASIC.calc(self, cw, ch)
	elif a == "notes": BASIC.notes(self, cw, ch)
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
	elif a == "dev": EXTRA.credits(self, cw, ch)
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
	var cols := 3; var m := 14.0 * _u; var tw := (cw - m * (cols + 1)) / cols; var top := 110.0 * _u
	var rows := int(ceil(float(APPS.size()) / cols)); var th := minf(tw * 1.05, (ch - top - 30.0 * _u - m * (rows - 1)) / rows)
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
			var isz := minf(minf(tw - 4 * _u, tw * 0.8 * _icon_scale), th - 22 * _u); tr.position = Vector2((tw - isz) * 0.5, 2 * _u); tr.size = Vector2(isz, isz); b.add_child(tr)
			var tl := _lbl(lbl_txt, 12, Color.WHITE); tl.mouse_filter = Control.MOUSE_FILTER_IGNORE; tl.position = Vector2(0, isz + 2 * _u); tl.size = Vector2(tw, th - isz - 2 * _u); tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; b.add_child(tl)

func _title(t: String, cw: float) -> void:
	var l := _lbl(t, 20, Color.WHITE); l.position = Vector2(0, 4 * _u); l.size = Vector2(cw, 34 * _u); content.add_child(l)

func _map(cw: float, ch: float) -> void:
	_title("الخريطة", cw)
	if mapfly != null: mapfly.build_in(content, Vector2(cw, ch), _u, _accent, _font, close)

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
var _say_txt := ""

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

# The app builders live in ui/phone_apps/. These are the host-side entry points the dispatcher and the tests use.
const MSG := preload("res://ui/phone_apps/messages.gd")
const SESS := preload("res://ui/phone_apps/session_chat.gd")
const SETA := preload("res://ui/phone_apps/settings_app.gd")
var msg := MSG.new()
var sess := SESS.new()
var seta := SETA.new()
func _th_load(a: String) -> Dictionary: return msg.load_threads(a)
func reply_thread(a: String, tid: String, opt: int) -> void: msg.reply(self, a, tid, opt)
func _threads(a: String, cw: float, ch: float) -> void: msg.build(self, a, cw, ch)
func _net_chat(cw: float, ch: float) -> void: sess.build(self, cw, ch)
func _net_type(cw: float, ch: float) -> void: sess.type_page(self, cw, ch)
func _type_key(k: String) -> void: sess.key(self, k)
func _settings(cw: float, ch: float) -> void: seta.build(self, cw, ch)
