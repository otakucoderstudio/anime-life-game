extends CanvasLayer
# Virtual joystick (left), drag-to-look (right), view toggle button.
# Exposes `move` (Vector2, -1..1), `take_look()` (accumulated drag in pixels) and signals.
signal view_toggled
signal back_pressed
var move := Vector2.ZERO
var _look := Vector2.ZERO
var _stick_id := -1
var _look_id := -1
var _origin := Vector2(170, 480)
var _knob := Vector2.ZERO
const RADIUS := 80.0
var base: Control
var knob: Control

func _ready() -> void:
	layer = 50
	base = _disc(RADIUS, Color(1, 1, 1, 0.18)); base.position = _origin - Vector2(RADIUS, RADIUS)
	knob = _disc(36.0, Color(1, 1, 1, 0.45)); knob.position = _origin - Vector2(36, 36)
	add_child(base); add_child(knob)
	var vb := Button.new(); vb.text = "View"; vb.custom_minimum_size = Vector2(120, 64); vb.position = Vector2(1152 - 140, 70)
	vb.add_theme_font_size_override("font_size", 22); vb.pressed.connect(func(): view_toggled.emit()); add_child(vb)
	var bb := Button.new(); bb.text = "Back"; bb.custom_minimum_size = Vector2(120, 64); bb.position = Vector2(1152 - 140, 140)
	bb.add_theme_font_size_override("font_size", 22); bb.pressed.connect(func(): back_pressed.emit()); add_child(bb)

func _disc(r: float, col: Color) -> Control:
	var p := Panel.new(); p.custom_minimum_size = Vector2(r * 2, r * 2); p.size = Vector2(r * 2, r * 2)
	var sb := StyleBoxFlat.new(); sb.bg_color = col; sb.set_corner_radius_all(int(r)); p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func take_look() -> Vector2:
	var l := _look; _look = Vector2.ZERO; return l

func _stick_to(pos: Vector2) -> void:
	var d := (pos - _origin).limit_length(RADIUS)
	knob.position = _origin + d - Vector2(36, 36)
	move = d / RADIUS

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var pos: Vector2 = e.position
		if e.pressed:
			if pos.x < 576 and _stick_id == -1:
				_stick_id = e.index; _stick_to(pos)
			elif pos.x >= 576 and _look_id == -1 and pos.x < 1152 - 160:
				_look_id = e.index
		else:
			if e.index == _stick_id:
				_stick_id = -1; move = Vector2.ZERO; knob.position = _origin - Vector2(36, 36)
			elif e.index == _look_id:
				_look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == _stick_id: _stick_to(e.position)
		elif e.index == _look_id: _look += e.relative
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
		_look += e.relative
