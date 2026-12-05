extends CanvasLayer
# B2 cab controls (Hotaru HUD icons v2). Shown only while the player stands in the cab zone of the lead car.
# Every button here has real behaviour behind it: nothing is a placeholder. Buttons not yet wired are not shown.
const UI := "res://assets/ui/train_cab/"
var player: Node = null
var touch: Node = null
var _off_shown := false   # the Get off prompt is on screen
var train: Node = null
var active := false
var _btns: Array = []
var panel: Control
var _tex := {}
var _held_brake := false

func _ready() -> void:
	# Above the touch layer (50): the touch layer draws the interact prompt in the same bottom-right corner, and while it
	# was on top it took the taps meant for the cab row. Nothing may sit on top of these controls.
	layer = 60
	panel = Control.new(); panel.name = "CabPanel"; panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	_add("horn", "horn", false, func(): if train != null: train.horn())
	_add("door_open", "door_open", false, func(): if train != null: train.set_doors_manual(true))
	_add("door_close", "door_close", false, func(): if train != null: train.set_doors_manual(false))
	_add("emergency_brake", "emergency_brake", true, func(): if train != null: train.set_emergency_brake(not train.eb))
	_add("throttle_up", "throttle_up", false, func(): if train != null: train.nudge_speed(1))
	_add("throttle_down", "throttle_down", false, func(): if train != null: train.nudge_speed(-1))
	_add("brake", "brake", true, func(): if train != null: train.set_service_brake(_held_brake))
	_add("uncouple", "door_unlock", false, func(): if train != null: train.uncouple())
	_add("couple", "door_lock", false, func(): if train != null: train.couple())
	_add("map", "map", false, func():
		if touch != null and touch.extra != null and not touch.extra.full: touch.extra._open_map())
	panel.visible = false
	if touch != null and touch.get("extra") != null:
		for b in _btns:
			if not touch.extra.excl.has(b): touch.extra.excl.append(b)

func _t(nm: String) -> Texture2D:
	if not _tex.has(nm):
		var p := UI + nm + ".png"
		_tex[nm] = load(p) if ResourceLoader.exists(p) else null
	return _tex[nm]

func _add(id: String, icon: String, toggle: bool, act: Callable) -> void:
	var b := TextureButton.new()
	b.name = id
	b.texture_normal = _t("hud_" + icon)
	b.texture_pressed = _t("hud_" + icon + "_pressed")
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(72, 72); b.size = Vector2(72, 72)
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	if toggle:
		b.toggled.connect(func(on: bool):
			if id == "brake": _held_brake = on
			act.call())
	else:
		b.pressed.connect(func(): act.call())
	panel.add_child(b)
	_btns.append(b)

# The cab zone: a box on the lead car, from the floor up to head height, from the cab front to just behind the desk.
# Kept here rather than in train.gd so the controls own the trigger and the car model can change without touching it.
func in_cab() -> bool:
	if train == null or player == null or train._cars.is_empty(): return false
	var lead: Node3D = train._cars[0]
	var lp: Vector3 = lead.to_local(player.global_position)
	return absf(lp.x) <= 1.44 and lp.z >= -9.9 and lp.z <= -6.3 and lp.y >= 0.9 and lp.y <= 2.5

func _process(_dt: float) -> void:
	var on: bool = in_cab()
	if on != active:
		active = on
		panel.visible = on
		if on:
			_layout()
	if on and train != null:
		var b: Node = _btns[3]
		if b.button_pressed != train.eb: b.set_pressed_no_signal(train.eb)
	# Get off: a rider steps out while the doors are open. The prompt is ours only while we show it.
	if train != null and touch != null and train.has_method("is_riding"):
		var riding: bool = train.has_method("can_get_off") and train.can_get_off()
		# The prompt is never dead. Riding in a car that cannot let him out, it says what to do instead of doing nothing:
		# if a neighbouring car stands at the platform with its doors open, walk to it; otherwise wait for the stop.
		var wait_stop: bool = (not riding) and train.is_riding()
		if wait_stop:
			var other_open := false
			for i in train.car_doors.size():
				if i != train._ride_car and bool(train.car_doors[i]): other_open = true
			touch.show_open("Walk to an open car" if other_open else "Get off at the next stop")
			_off_shown = true
			touch.take_open()
		elif riding:
			touch.show_open("Get off")
			_off_shown = true
			if touch.take_open():
				train.get_off()
				touch.hide_open()
				_off_shown = false
		elif _off_shown:
			touch.hide_open()
			_off_shown = false

func _layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var d := 72.0
	var gap := 8.0
	var n: int = _btns.size()
	var w: float = float(n) * d + float(n - 1) * gap
	# The touch layer's interact prompt ("Get off", "Sit") owns the bottom-right corner: 120 px square with a 30 px
	# margin, so the row stops 150 px short of the right edge and keeps a band of its own clear of it.
	var x0: float = maxf(24.0, vp.x - w - 24.0 - 150.0)
	var y: float = vp.y - d - 24.0
	for i in n:
		var b: Control = _btns[i]
		b.size = Vector2(d, d)
		b.position = Vector2(x0 + float(i) * (d + gap), y)
