extends CanvasLayer
# Virtual joystick (left half), drag-to-look (right half), jump button. Sizes follow the real viewport, so wide phones work.
var _jump := false
signal quality_pressed
var move := Vector2.ZERO
var _look := Vector2.ZERO
var _stick_id := -1
var _look_id := -1
var _knob := Vector2.ZERO
const RADIUS := 80.0
var base: Control
var knob: Control
var btn: Button
var qbtn: Button
var hint: Label
var obtn: Button   # "Open" prompt, shown only next to a door
var obtn2: Button  # second prompt above the first (a bus seat pair: aisle seat and window seat)
var _open := false
var _open2 := false

func _origin() -> Vector2:
	var s := get_viewport().get_visible_rect().size
	return Vector2(190, s.y - 170)

func _ready() -> void:
	layer = 50
	base = _disc(RADIUS, Color(1, 1, 1, 0.18))
	knob = _disc(36.0, Color(1, 1, 1, 0.45))
	add_child(base); add_child(knob)
	btn = Button.new(); btn.text = "Jump"; btn.custom_minimum_size = Vector2(130, 70)
	btn.add_theme_font_size_override("font_size", 24); btn.button_down.connect(func(): _jump = true); add_child(btn)
	qbtn = Button.new(); qbtn.custom_minimum_size = Vector2(240, 70)
	qbtn.add_theme_font_size_override("font_size", 22); qbtn.pressed.connect(func(): quality_pressed.emit()); add_child(qbtn)
	hint = Label.new(); hint.add_theme_font_size_override("font_size", 30); hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 8); hint.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(hint)
	obtn = Button.new(); obtn.custom_minimum_size = Vector2(260, 96); obtn.visible = false
	obtn.add_theme_font_size_override("font_size", 30); obtn.button_down.connect(func(): _open = true); add_child(obtn)
	obtn2 = Button.new(); obtn2.custom_minimum_size = Vector2(260, 96); obtn2.visible = false
	obtn2.add_theme_font_size_override("font_size", 30); obtn2.button_down.connect(func(): _open2 = true); add_child(obtn2)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	base.position = _origin() - Vector2(RADIUS, RADIUS)
	knob.position = _origin() - Vector2(36, 36)
	btn.position = Vector2(s.x - 160, 24)
	qbtn.position = Vector2(s.x - 260, 104)
	hint.position = Vector2(24, 24)
	obtn.position = Vector2(s.x - 300, s.y - 150)
	obtn2.position = Vector2(s.x - 300, s.y - 260)

func _disc(r: float, col: Color) -> Control:
	var p := Panel.new(); p.custom_minimum_size = Vector2(r * 2, r * 2); p.size = Vector2(r * 2, r * 2)
	var sb := StyleBoxFlat.new(); sb.bg_color = col; sb.set_corner_radius_all(int(r)); p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func show_open(text: String) -> void:
	obtn.text = text; obtn.visible = true

func hide_open() -> void:
	obtn.visible = false; obtn2.visible = false

func show_open2(text: String) -> void:
	obtn2.text = text; obtn2.visible = true

func take_open2() -> bool:
	var o := _open2; _open2 = false
	return o

# true once per tap on the Open button, or while the accept key is held (desktop)
func take_open() -> bool:
	var o := _open; _open = false
	return o or Input.is_action_pressed("ui_accept")

func take_jump() -> bool:
	var j := _jump; _jump = false; return j

func take_look() -> Vector2:
	var l := _look; _look = Vector2.ZERO; return l

func _stick_to(pos: Vector2) -> void:
	var d := (pos - _origin()).limit_length(RADIUS)
	knob.position = _origin() + d - Vector2(36, 36)
	move = d / RADIUS

func _input(e: InputEvent) -> void:
	var half := get_viewport().get_visible_rect().size.x * 0.5
	var s := get_viewport().get_visible_rect().size
	if e is InputEventScreenTouch:
		var pos: Vector2 = e.position
		if e.pressed:
			if pos.x < half and _stick_id == -1:
				_stick_id = e.index; _stick_to(pos)
			elif pos.x >= half and _look_id == -1 and not (Rect2(s.x - 170, 14, 150, 90).has_point(pos) or Rect2(s.x - 270, 94, 250, 90).has_point(pos)):
				_look_id = e.index
		else:
			if e.index == _stick_id:
				_stick_id = -1; move = Vector2.ZERO; knob.position = _origin() - Vector2(36, 36)
			elif e.index == _look_id:
				_look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == _stick_id: _stick_to(e.position)
		elif e.index == _look_id: _look += e.relative
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
		_look += e.relative
