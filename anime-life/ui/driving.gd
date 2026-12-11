extends CanvasLayer
# Driving HUD (Hotaru driving pack v1.2b art). Shown only while the player sits in a drivable seat. Multi-touch: every finger is tracked by its own index,
# so gas + steering + horn work together. No hidden costs: nothing here is visible outside a vehicle (the phone draw budget is untouched).
# Reads: gas, brake (0 or 1), steer (-1..1), horn (held), lights_on, ind_l, ind_r, hazard, engine_on. Writes: fuel (set by the vehicle).
signal engine_start_requested
signal engine_stop_requested
signal horn_pressed
signal toggled(what: String)
const UI := "res://assets/ui/driving/"
const IGN_T := 0.8            # hold time for the key
const WHEEL_LOCK := 135.0     # visual lock-to-lock, degrees each way
const WHEEL_SNAP := 300.0     # deg/s snap-back after release (more drag at speed, see snap_rate)
const ARROW_RATE := 200.0     # deg/s the wheel moves while an arrow is held
const DEAD := 3.0
var player: Node = null
var touch: Node = null
var active := false
var has_fuel := false
var engine_on := false
var gas := 0.0
var brake := 0.0
var steer := 0.0
var horn := false
var lights_on := false
var ind_l := false
var ind_r := false
var hazard := false
var fuel := 100.0
var vehicle_speed := 0.0       # set by the vehicle: the key only switches the engine off when stopped
var mode := "wheel"            # "wheel" or "arrows", saved between sessions
var wheel_deg := 0.0
var ign_t := 0.0
var _ctl := {}                 # name -> {tex node, rect getter}
var _held := {}                # name -> true while a finger is on it
var _touch := {}               # finger index -> control name
var _wheel_id := -1
var _wheel_off := 0.0
var _ign_down := 0.0
var _tex := {}
var nodes := {}
var excl: Array = []           # controls that must not start the joystick or the look drag (read by touch.gd)
var fuel_frame: TextureRect
var fuel_bar: TextureProgressBar
var fuel_label: Label
var ign_track: TextureRect
var ign_fill: TextureProgressBar
var wheel: TextureRect
var wscale: TextureRect
var blink := 0.0
var _lit := true        # last blink phase we skinned for: 2 texture updates a second, not one per frame

func _t(nm: String) -> Texture2D:
	if not _tex.has(nm): _tex[nm] = load(UI + nm + ".png")
	return _tex[nm]

func _mk(nm: String, tex: String) -> TextureRect:
	var r := TextureRect.new(); r.texture = _t(tex); r.ignore_texture_size = true; r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.visible = false; add_child(r); nodes[nm] = r; return r

func _ready() -> void:
	layer = 52
	var cf := ConfigFile.new()
	if cf.load("user://driving.cfg") == OK: mode = String(cf.get_value("driving", "mode", "wheel"))
	for n in ["btn_gas", "btn_brake", "btn_steer_left", "btn_steer_right", "btn_horn", "btn_lights", "btn_indicator_left", "btn_indicator_right", "btn_hazard"]:
		_mk(n, n + "_normal")
	_mk("btn_ignition", "btn_ignition_idle")
	_mk("btn_steer_mode", "btn_steer_mode_wheel_normal")
	wscale = _mk("steering_wheel_scale", "steering_wheel_scale"); wheel = _mk("steering_wheel", "steering_wheel_idle")
	ign_track = _mk("ignition_ring_track", "ignition_ring_track")
	ign_fill = TextureProgressBar.new(); ign_fill.texture_progress = _t("ignition_ring_fill"); ign_fill.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	ign_fill.nine_patch_stretch = false; ign_fill.max_value = 100.0; ign_fill.visible = false; ign_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(ign_fill)
	fuel_frame = _mk("hud_fuel_frame", "hud_fuel_frame")
	fuel_bar = TextureProgressBar.new(); fuel_bar.texture_progress = _t("hud_fuel_fill_normal"); fuel_bar.max_value = 100.0; fuel_bar.value = 100.0
	fuel_bar.visible = false; fuel_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(fuel_bar)
	fuel_label = Label.new(); fuel_label.add_theme_font_size_override("font_size", 26); fuel_label.add_theme_color_override("font_outline_color", Color.BLACK)
	fuel_label.add_theme_constant_override("outline_size", 6); fuel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; fuel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fuel_label.visible = false; fuel_label.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(fuel_label)
	get_viewport().size_changed.connect(_layout); _layout()

# Android: if the app is paused or loses focus while a finger is down the release never arrives, so gas/brake stay latched
# and the car drives off on its own when the player comes back. Same guard as touch.gd.
func _notification(what: int) -> void:
	if not active: return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_held.clear(); _touch.clear(); _wheel_id = -1; _ign_down = 0.0
		gas = 0.0; brake = 0.0; steer = 0.0; horn = false; wheel_deg = 0.0; ign_t = 0.0
		if ign_fill != null: ign_fill.visible = false
		_refresh()

# ---- layout (viewport pixels; the viewport stretch keeps it in step with touch.gd)
func _place(nm: String, pos: Vector2, d: float) -> void:
	var r: TextureRect = nodes[nm]; r.position = pos; r.size = Vector2(d, d)

func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	_place("btn_gas", Vector2(s.x - 190, s.y - 190), 160)
	_place("btn_brake", Vector2(s.x - 350, s.y - 170), 140)
	_place("btn_horn", Vector2(s.x - 190, s.y - 300), 90)
	_place("btn_lights", Vector2(s.x - 300, s.y - 290), 90)
	_place("btn_ignition", Vector2(s.x * 0.5 - 75, s.y - 170), 150)
	_place("ignition_ring_track", Vector2(s.x * 0.5 - 75, s.y - 170), 150)
	ign_fill.position = Vector2(s.x * 0.5 - 75, s.y - 170); ign_fill.size = Vector2(150, 150)
	ign_fill.texture_progress = _t("ignition_ring_fill")
	# the fill art is 384 px: scale the bar node, not the texture
	ign_fill.scale = Vector2(150.0 / 384.0, 150.0 / 384.0); ign_fill.size = Vector2(384, 384)
	_place("steering_wheel_scale", Vector2(60, s.y - 340), 300)
	_place("steering_wheel", Vector2(60 + 30, s.y - 340 + 30), 240)
	wheel.pivot_offset = Vector2(120, 120)
	_place("btn_steer_left", Vector2(40, s.y - 170), 130)
	_place("btn_steer_right", Vector2(190, s.y - 170), 130)
	_place("btn_steer_mode", Vector2(24, s.y - 440), 90)
	_place("btn_indicator_left", Vector2(170, 142), 76)
	_place("btn_indicator_right", Vector2(250, 142), 76)
	_place("btn_hazard", Vector2(330, 142), 76)
	fuel_frame.position = Vector2(170, 70); fuel_frame.size = Vector2(256, 64)
	fuel_bar.position = Vector2(170 + 56, 70 + 20); fuel_bar.scale = Vector2(144.0 / 288.0, 22.0 / 44.0); fuel_bar.size = Vector2(288, 44)
	fuel_label.position = Vector2(170 + 198, 70 + 15); fuel_label.size = Vector2(50, 34)
	_rebuild_excl()

func _rects() -> Dictionary:
	var out := {}
	for n in ["btn_gas", "btn_brake", "btn_horn", "btn_lights", "btn_ignition", "btn_steer_left", "btn_steer_right", "btn_steer_mode", "btn_indicator_left", "btn_indicator_right", "btn_hazard"]:
		var r: TextureRect = nodes[n]
		if r.visible: out[n] = Rect2(r.position, r.size)
	if wheel.visible:
		var c: Vector2 = wscale.position + wscale.size * 0.5
		out["wheel"] = Rect2(c - wscale.size * 0.55, wscale.size * 1.1)
	return out

func hit(pos: Vector2) -> bool:
	var rs := _rects()
	for n in rs:
		if (rs[n] as Rect2).grow(10).has_point(pos): return true
	return false

func _rebuild_excl() -> void:
	excl = []
	for n in nodes: excl.append(nodes[n])

# ---- state
func set_active(on: bool, fuel_gauge: bool) -> void:
	active = on; has_fuel = fuel_gauge
	var t = touch
	if t != null:
		t.base.visible = not on; t.knob.visible = not on; t.btn.visible = not on
		if on:
			var sz := get_viewport().get_visible_rect().size
			t.obtn.position = Vector2(sz.x - 150, 330)   # Stand up / Enter: top right under the quality button, clear of the pedals
			t.move = Vector2.ZERO
		else: t._layout()
	if not on:
		_held.clear(); _touch.clear(); _wheel_id = -1; gas = 0.0; brake = 0.0; steer = 0.0; horn = false; wheel_deg = 0.0; ign_t = 0.0; engine_on = false
	_refresh()

func set_engine(on: bool) -> void:
	engine_on = on; ign_t = 0.0; _refresh()

func _refresh() -> void:
	var a := active
	nodes["btn_ignition"].visible = a; ign_track.visible = a and not engine_on
	ign_fill.visible = a and not engine_on and ign_t > 0.0
	var run := a and engine_on
	for n in ["btn_gas", "btn_brake", "btn_horn", "btn_lights", "btn_indicator_left", "btn_indicator_right", "btn_hazard", "btn_steer_mode"]:
		nodes[n].visible = run
	nodes["btn_steer_left"].visible = run and mode == "arrows"; nodes["btn_steer_right"].visible = run and mode == "arrows"
	wscale.visible = run and mode == "wheel"; wheel.visible = run and mode == "wheel"
	fuel_frame.visible = a and has_fuel; fuel_bar.visible = a and has_fuel; fuel_label.visible = a and has_fuel
	nodes["btn_steer_mode"].texture = _t("btn_steer_mode_wheel_normal" if mode == "wheel" else "btn_steer_mode_arrows_normal")
	nodes["btn_ignition"].texture = _t("btn_ignition_on" if engine_on else "btn_ignition_idle")
	_skin()

func _skin() -> void:
	var tgl := {"btn_lights": lights_on, "btn_indicator_left": ind_l, "btn_indicator_right": ind_r, "btn_hazard": hazard}
	for n in ["btn_gas", "btn_brake", "btn_steer_left", "btn_steer_right", "btn_horn", "btn_lights", "btn_indicator_left", "btn_indicator_right", "btn_hazard"]:
		var pr: bool = _held.has(n)
		var nm: String = n + ("_pressed" if pr else "_normal")
		if tgl.has(n) and tgl[n] and not pr: nm = n + "_on"
		if n.begins_with("btn_indicator") and ind_blink(n): nm = n + "_on"
		nodes[n].texture = _t(nm)
	if engine_on: pass
	elif _held.has("btn_ignition"): nodes["btn_ignition"].texture = _t("btn_ignition_held")
	else: nodes["btn_ignition"].texture = _t("btn_ignition_idle")
	wheel.texture = _t("steering_wheel_active" if _wheel_id != -1 else "steering_wheel_idle")

func ind_blink(n: String) -> bool:
	var on: bool = fposmod(blink, 0.66) < 0.33
	if hazard: return on
	if n == "btn_indicator_left": return ind_l and on
	return ind_r and on

func blink_on(side: int) -> bool:   # side -1 left, +1 right; the lamps use this too
	var on: bool = fposmod(blink, 0.66) < 0.33
	return on and (hazard or (side < 0 and ind_l) or (side > 0 and ind_r))

func set_fuel(f: float) -> void:
	fuel = clampf(f, 0.0, 100.0)
	fuel_bar.value = fuel
	fuel_bar.texture_progress = _t("hud_fuel_fill_critical" if fuel <= 10.0 else ("hud_fuel_fill_low" if fuel <= 25.0 else "hud_fuel_fill_normal"))
	fuel_label.text = "%d%%" % int(round(fuel))

# ---- input (multi-touch by finger index)
func press(name: String, idx := 90) -> void:
	_touch[idx] = name; _down(name, Vector2.ZERO, idx)

func release(idx := 90) -> void:
	if _touch.has(idx): _up(_touch[idx], idx); _touch.erase(idx)

func _down(name: String, pos: Vector2, idx: int) -> void:
	_held[name] = true
	match name:
		"btn_gas": gas = 1.0
		"btn_brake": brake = 1.0
		"btn_horn": horn = true; horn_pressed.emit()
		"btn_lights": lights_on = not lights_on; toggled.emit("lights")
		"btn_indicator_left": ind_l = not ind_l; ind_r = false if ind_l else ind_r; hazard = false; toggled.emit("indicator")
		"btn_indicator_right": ind_r = not ind_r; ind_l = false if ind_r else ind_l; hazard = false; toggled.emit("indicator")
		"btn_hazard": hazard = not hazard; ind_l = false; ind_r = false; toggled.emit("hazard")
		"btn_steer_mode":
			mode = "arrows" if mode == "wheel" else "wheel"; wheel_deg = 0.0; steer = 0.0
			var cf := ConfigFile.new(); cf.set_value("driving", "mode", mode); cf.save("user://driving.cfg")
			_refresh()
		"btn_ignition": _ign_down = 0.0; ign_t = 0.0 if not engine_on else ign_t
		"wheel": _wheel_id = idx; _wheel_off = wrapf(_finger_deg(pos) - wheel_deg, -180.0, 180.0)
	_skin()

func _up(name: String, idx: int) -> void:
	_held.erase(name)
	match name:
		"btn_gas": gas = 0.0
		"btn_brake": brake = 0.0
		"btn_horn": horn = false
		"btn_ignition":
			if engine_on and _ign_down < 0.4 and absf(vehicle_speed) < 0.3: engine_stop_requested.emit()
			elif not engine_on: ign_t = 0.0; ign_fill.value = 0.0; ign_fill.visible = false
		"wheel": _wheel_id = -1
	_skin()

func _finger_deg(pos: Vector2) -> float:
	var c: Vector2 = wscale.position + wscale.size * 0.5
	return rad_to_deg(atan2(pos.x - c.x, -(pos.y - c.y)))   # 0 = 12 o'clock, clockwise positive

func _input(e: InputEvent) -> void:
	if not active: return
	if e is InputEventScreenTouch:
		var pos: Vector2 = e.position
		if e.pressed:
			var rs := _rects()
			for n in rs:
				if (rs[n] as Rect2).grow(10).has_point(pos):
					_touch[e.index] = n; _down(n, pos, e.index); get_viewport().set_input_as_handled(); return
		elif _touch.has(e.index):
			var n: String = _touch[e.index]; _touch.erase(e.index); _up(n, e.index); get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		if e.index == _wheel_id: wheel_deg = clampf(wrapf(_finger_deg(e.position) - _wheel_off, -180.0, 180.0), -WHEEL_LOCK, WHEEL_LOCK)

func _process(dt: float) -> void:
	if not active: return
	blink += dt
	if _held.has("btn_ignition") and not engine_on:
		_ign_down += dt
		ign_t = minf(ign_t + dt / IGN_T * 100.0, 100.0); ign_fill.value = ign_t; ign_fill.visible = true
		if ign_t >= 100.0: _held.erase("btn_ignition"); _touch_clear("btn_ignition"); ign_t = 0.0; ign_fill.visible = false; engine_start_requested.emit()
	elif _held.has("btn_ignition"): _ign_down += dt
	# keyboard (desktop and tests): arrows / WASD-style actions
	var kx := Input.get_axis("ui_left", "ui_right")
	var kg := Input.is_action_pressed("ui_up"); var kb := Input.is_action_pressed("ui_down")
	if engine_on:
		gas = 1.0 if (kg or _held.has("btn_gas")) else 0.0
		brake = 1.0 if (kb or _held.has("btn_brake")) else 0.0
		_steer(dt, kx)
	else:
		gas = 0.0; brake = 0.0; steer = 0.0
	var lit: bool = fposmod(blink, 0.66) < 0.33
	if lit != _lit:
		_lit = lit
		if ind_l or ind_r or hazard: _skin()

func _touch_clear(n: String) -> void:
	for k in _touch.keys():
		if _touch[k] == n: _touch.erase(k)

func _steer(dt: float, kx: float) -> void:
	var tgt := wheel_deg
	if mode == "arrows" or absf(kx) > 0.1:
		var dir := 0.0
		if _held.has("btn_steer_left"): dir -= 1.0
		if _held.has("btn_steer_right"): dir += 1.0
		dir += kx
		dir = clampf(dir, -1.0, 1.0)
		if absf(dir) > 0.01: wheel_deg = move_toward(wheel_deg, dir * WHEEL_LOCK, ARROW_RATE * dt)
		else: wheel_deg = move_toward(wheel_deg, 0.0, snap_rate() * dt)
	elif _wheel_id == -1:
		wheel_deg = move_toward(wheel_deg, 0.0, snap_rate() * dt)
	wheel.rotation_degrees = wheel_deg
	var a := absf(wheel_deg)
	if a < DEAD: steer = 0.0
	else: steer = signf(wheel_deg) * pow(clampf((a - DEAD) / (WHEEL_LOCK - DEAD), 0.0, 1.0), 1.3)

func snap_rate() -> float:
	return WHEEL_SNAP if absf(vehicle_speed) < 4.0 else 220.0
