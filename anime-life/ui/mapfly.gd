extends CanvasLayer
# Minimap (top-left), tap it for the full map, and a Fly toggle (dev-style free flight, no collision).
# The map is one image painted once from data/map_v7.json (roads, lots, sea); the minimap and the full map only draw a part of it, no extra nodes or meshes.
const PX := 1.5   # metres per map pixel
const MINI := 220.0
const MINI_SPAN := 150.0   # metres across the minimap
var player: Node3D
var tex: ImageTexture
var ext_x := Vector2(-340, 450)
var ext_z := Vector2(-270, 260)
var mini: Control
var full := false
var flybtn: Button
var upbtn: Button
var dnbtn: Button
var up_held := false
var dn_held := false
var _t := 0.0
var excl: Array = []   # controls that must not start the stick or look (read by touch.gd)

func _ready() -> void:
	layer = 51
	_paint()
	mini = Control.new(); mini.custom_minimum_size = Vector2(MINI, MINI); mini.size = Vector2(MINI, MINI); mini.clip_contents = true
	mini.mouse_filter = Control.MOUSE_FILTER_STOP
	mini.draw.connect(_draw_map); mini.gui_input.connect(_mini_input); add_child(mini)
	flybtn = _btn("Fly", Vector2(100, 56)); flybtn.pressed.connect(_toggle_fly)
	upbtn = _btn("Up", Vector2(100, 90)); dnbtn = _btn("Down", Vector2(100, 90))
	upbtn.button_down.connect(func(): up_held = true); upbtn.button_up.connect(func(): up_held = false)
	dnbtn.button_down.connect(func(): dn_held = true); dnbtn.button_up.connect(func(): dn_held = false)
	upbtn.visible = false; dnbtn.visible = false
	get_viewport().size_changed.connect(_layout); _layout()

func _btn(t: String, sz: Vector2) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = sz; b.size = sz; b.add_theme_font_size_override("font_size", 24); add_child(b); return b

func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	if full:
		var k := minf((s.x - 40.0) / float(tex.get_width()), (s.y - 40.0) / float(tex.get_height()))
		mini.size = Vector2(tex.get_width(), tex.get_height()) * k; mini.position = (s - mini.size) * 0.5
	else:
		mini.size = Vector2(MINI, MINI); mini.position = Vector2(24, 70)
	flybtn.position = Vector2(24, 70 + MINI + 10)
	upbtn.position = Vector2(s.x - 130, s.y * 0.5 - 100); dnbtn.position = Vector2(s.x - 130, s.y * 0.5 + 10)
	excl = [mini, flybtn, upbtn, dnbtn]
	mini.queue_redraw()

func _paint() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v7.json"))
	var w := int((ext_x.y - ext_x.x) / PX); var h := int((ext_z.y - ext_z.x) / PX)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8); img.fill(Color(0.36, 0.45, 0.32))
	var sea := _px(Vector2(ext_x.x, float(d.sea_z))); img.fill_rect(Rect2i(0, 0, w, clampi(int(sea.y), 0, h)), Color(0.22, 0.42, 0.62))
	var cr: Array = d.core_rect; _rect(img, cr[0], cr[1], cr[2], cr[3], Color(0.42, 0.42, 0.44))
	var rw := float(d.road_w) * 0.5
	for r in d.roads:
		if String(r.axis) == "z": _rect(img, float(r.c) - rw, float(r.c) + rw, float(r.a), float(r.b), Color(0.42, 0.42, 0.44))
		else: _rect(img, float(r.a), float(r.b), float(r.c) - rw, float(r.c) + rw, Color(0.42, 0.42, 0.44))
	for l in d.lots:
		var c := Color.from_hsv(float(String(l[1]).hash() % 360) / 360.0, 0.35, 0.85)
		_rect(img, l[2], l[3], l[4], l[5], c)
	tex = ImageTexture.create_from_image(img)

func _px(p: Vector2) -> Vector2: return Vector2((p.x - ext_x.x) / PX, (p.y - ext_z.x) / PX)
func _rect(img: Image, x0: float, x1: float, z0: float, z1: float, c: Color) -> void:
	var a := _px(Vector2(minf(x0, x1), minf(z0, z1))); var b := _px(Vector2(maxf(x0, x1), maxf(z0, z1)))
	var r := Rect2i(Vector2i(int(a.x), int(a.y)), Vector2i(maxi(int(b.x - a.x), 1), maxi(int(b.y - a.y), 1)))
	r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0: img.fill_rect(r, c)

func _draw_map() -> void:
	if tex == null or player == null: return
	var sz := mini.size
	var pp := _px(Vector2(player.global_position.x, player.global_position.z))
	var yaw: float = player.get("yaw") if player.get("yaw") != null else 0.0
	if full:
		mini.draw_texture_rect(tex, Rect2(Vector2.ZERO, sz), false)
		var k := sz.x / float(tex.get_width()); _arrow(pp * k, yaw, 9.0)
	else:
		var span := MINI_SPAN / PX
		mini.draw_texture_rect_region(tex, Rect2(Vector2.ZERO, sz), Rect2(pp - Vector2(span, span) * 0.5, Vector2(span, span)))
		_arrow(sz * 0.5, yaw, 8.0)
	mini.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.9), false, 3.0)

func _arrow(c: Vector2, yaw: float, r: float) -> void:
	var f := Vector2(-sin(yaw), -cos(yaw)); var n := Vector2(-f.y, f.x)
	mini.draw_colored_polygon(PackedVector2Array([c + f * r * 1.5, c - f * r + n * r * 0.9, c - f * r * 0.4, c - f * r - n * r * 0.9]), Color(1, 0.15, 0.1))

func _mini_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
		full = not full; _layout()

func _toggle_fly() -> void:
	if player == null: return
	var on: bool = not player.fly
	player.set_fly(on)
	flybtn.text = "Fly: on" if on else "Fly"
	upbtn.visible = on; dnbtn.visible = on

func _process(dt: float) -> void:
	_t += dt
	if player != null:
		player.fly_vert = (1.0 if up_held else 0.0) - (1.0 if dn_held else 0.0)
	if _t > 0.1 or full != (mini.size.x > MINI + 1.0): _t = 0.0; mini.queue_redraw()
