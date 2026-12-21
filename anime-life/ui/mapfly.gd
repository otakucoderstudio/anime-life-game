extends CanvasLayer
# A small map thumbnail (top-left, one draw call); tap it to open the phone on its Map app. The map lives INSIDE the phone screen (ui/phone_host.gd calls build_in): player arrow, place pins, zoom, drag, Fly toggle.
# The far map is one image painted once from data/map_v7.json (sea, beach, roads, lots); the playable town is a second, finer image (0.3 m per pixel) with pavements, lane lines, park trees and building footprints.
const PX := 1.5   # metres per map pixel
const PlayerScript := preload("res://player/player.gd")
var player: PlayerScript
var targets: Array = []   # [{node, label}] vehicles to find: a marker on the map and a distance + direction under the thumbnail
var finder: Label
var tex: ImageTexture
var ext_x := Vector2(-340, 450)
var ext_z := Vector2(-270, 260)
var phone: Node = null   # ui/phone_host.gd: the map opens in its Map app
var core_tex: ImageTexture
var mapc: Control = null   # the live map control inside the phone (null while the phone shows another app)
var view_c := Vector2.ZERO
var view_s := 2.0   # screen px per metre
var _pu := 1.0
var _accent := Color("#e86a92")
var _font: Font
var _flybtn_phone: Button = null
var thumb: TextureButton
var full := false
var flybtn: Button
var upbtn: Button
var dnbtn: Button
var up_held := false
var dn_held := false
var _t := 0.0            # pulse clock: never reset, or the player ring never finishes a cycle
var _t_draw := 0.0       # redraw throttle: the map repaints 10 times a second
var markers: Array = []   # [{icon: texture name, p: Vector2(x, z)}] place-type pins from Hotaru's map icon set
var _icons := {}
const ICON_PX := 30.0
var excl: Array = []   # controls that must not start the stick or look (read by touch.gd)

const CORE := Rect2(-125.0, -190.0, 365.0, 208.0)   # x -125..240, z -190..18: covers the east extension
const CPX := 0.3
const LAND := Color("#a9cf8d")
const ROAD := Color("#4b505c")
const PAVE := Color("#d8d1c2")
const SAFE := preload("res://ui/safe.gd")

func _ready() -> void:
	layer = 51
	_paint()
	thumb = TextureButton.new(); thumb.texture_normal = tex; thumb.ignore_texture_size = true; thumb.stretch_mode = TextureButton.STRETCH_SCALE
	thumb.size = Vector2(120, 80); thumb.pressed.connect(_open_map); add_child(thumb)
	finder = Label.new(); finder.add_theme_font_size_override("font_size", 22); finder.add_theme_color_override("font_outline_color", Color.BLACK)
	finder.add_theme_constant_override("outline_size", 6); finder.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(finder)
	# on-screen controls while flying (flight is a game control, not a phone app): leave flight, up, down
	flybtn = _btn("Fly: on", Vector2(130, 56)); flybtn.pressed.connect(func(): _set_fly(false)); flybtn.visible = false
	upbtn = _btn("Up", Vector2(100, 90)); dnbtn = _btn("Down", Vector2(100, 90))
	upbtn.button_down.connect(func(): up_held = true); upbtn.button_up.connect(func(): up_held = false)
	dnbtn.button_down.connect(func(): dn_held = true); dnbtn.button_up.connect(func(): dn_held = false)
	upbtn.visible = false; dnbtn.visible = false
	get_viewport().size_changed.connect(_layout); _layout()

func _btn(t: String, sz: Vector2) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = sz; b.size = sz; b.add_theme_font_size_override("font_size", 24); add_child(b); return b

func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	var m: Vector2 = SAFE.insets(self)          # below the status bar and the camera cutout
	thumb.position = Vector2(m.x, m.y + 46); finder.position = Vector2(m.x, m.y + 130)
	flybtn.position = Vector2(s.x * 0.5 - 65, s.y - 70)
	upbtn.position = Vector2(s.x - 130, s.y * 0.5 - 100); dnbtn.position = Vector2(s.x - 130, s.y * 0.5 + 10)
	excl = [thumb, flybtn, upbtn, dnbtn]

# ---------------------------------------------------------------- painting
func _px(p: Vector2) -> Vector2: return Vector2((p.x - ext_x.x) / PX, (p.y - ext_z.x) / PX)

# rectangle in world metres onto an image whose pixel (0,0) is world `org` at `s` metres per pixel
func _r(img: Image, org: Vector2, s: float, x0: float, x1: float, z0: float, z1: float, c: Color) -> void:
	var ax := int(floor((minf(x0, x1) - org.x) / s)); var az := int(floor((minf(z0, z1) - org.y) / s))
	var bx := int(ceil((maxf(x0, x1) - org.x) / s)); var bz := int(ceil((maxf(z0, z1) - org.y) / s))
	var r := Rect2i(ax, az, maxi(bx - ax, 1), maxi(bz - az, 1)).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.size.x > 0 and r.size.y > 0: img.fill_rect(r, c)

# a footprint: darker rim, body, lighter roof inset
func _bld(img: Image, org: Vector2, s: float, x0: float, x1: float, z0: float, z1: float, c: Color, rim: float) -> void:
	_r(img, org, s, x0, x1, z0, z1, c.darkened(0.42))
	var w := minf(x1 - x0, z1 - z0)
	var m := minf(rim, w * 0.3)
	_r(img, org, s, x0 + m, x1 - m, z0 + m, z1 - m, c)
	if w > 5.0 * rim:
		var m2 := m + rim * 1.6
		_r(img, org, s, x0 + m2, x1 - m2, z0 + m2, z1 - m2, c.lightened(0.16))

func _disc(img: Image, org: Vector2, s: float, cx: float, cz: float, rad: float, c: Color) -> void:
	var px := (cx - org.x) / s; var pz := (cz - org.y) / s; var rr := rad / s
	for y in range(int(pz - rr) - 1, int(pz + rr) + 2):
		for x in range(int(px - rr) - 1, int(px + rr) + 2):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height(): continue
			if Vector2(x + 0.5 - px, y + 0.5 - pz).length() <= rr: img.set_pixel(x, y, c)

func _lot_colour(name: String, kind: String) -> Color:
	var h := float(name.hash() % 1000) / 1000.0
	if kind == "school": return Color("#f2cf6b")
	if kind == "lane_house" or name.begins_with("house") or name == "home_exterior": return Color("#d98c6c")
	if name.begins_with("apartment"): return Color("#e8a0b8")
	if name.begins_with("shop_") or name == "station_exterior": return Color.from_hsv(0.02 + h * 0.14, 0.42, 0.93)
	# generated blocks: calm blue-grey and sand tones
	return Color.from_hsv(0.52 + h * 0.12 if h < 0.6 else 0.10 + h * 0.04, 0.20, 0.88)

func _paint() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v7.json"))
	var w := int((ext_x.y - ext_x.x) / PX); var h := int((ext_z.y - ext_z.x) / PX)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8); img.fill(LAND)
	var org := Vector2(ext_x.x, ext_z.x)
	# sea: lighter near the shore, with a sand strip
	var sea_y := clampi(int(_px(Vector2(ext_x.x, float(d.sea_z))).y), 0, h)
	for y in sea_y:
		img.fill_rect(Rect2i(0, y, w, 1), Color("#3f8fc0").lerp(Color("#8fd0e6"), pow(float(y) / maxf(float(sea_y), 1.0), 2.0)))
	img.fill_rect(Rect2i(0, sea_y, w, 5), Color("#ecdfaf"))
	var rw := float(d.road_w) * 0.5
	var sw := float(d.sidewalk) * 0.0 + 3.0
	for r in d.roads:   # pavement first, then asphalt, so crossings stay clean
		if String(r.axis) == "z": _r(img, org, PX, float(r.c) - rw - sw, float(r.c) + rw + sw, float(r.a), float(r.b), PAVE)
		else: _r(img, org, PX, float(r.a), float(r.b), float(r.c) - rw - sw, float(r.c) + rw + sw, PAVE)
	for r in d.roads:
		if String(r.axis) == "z": _r(img, org, PX, float(r.c) - rw, float(r.c) + rw, float(r.a), float(r.b), ROAD)
		else: _r(img, org, PX, float(r.a), float(r.b), float(r.c) - rw, float(r.c) + rw, ROAD)
	for l in d.lots:
		_bld(img, org, PX, l[2], l[3], l[4], l[5], _lot_colour(String(l[1]), ""), PX * 0.8)
	tex = ImageTexture.create_from_image(img)
	_paint_core()

func _paint_core() -> void:
	# the playable town (district.json roads, park, map_v4.json lots) is real 3D, so the far-field data has none of it: a finer image of it goes on top of the far map
	var w := int(CORE.size.x / CPX); var h := int(CORE.size.y / CPX)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8); img.fill(Color(LAND.r, LAND.g, LAND.b, 1.0))
	var org := CORE.position
	var dd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/district.json"))
	var hw := float(dd.road_width) * 0.5; var sw := float(dd.sidewalk_width)
	for r in dd.roads:
		var a := float(r.at); var f := minf(float(r.from), float(r.to)); var t := maxf(float(r.from), float(r.to))
		if String(r.axis) == "z": _r(img, org, CPX, a - hw - sw, a + hw + sw, f - sw, t + sw, PAVE)
		else: _r(img, org, CPX, f - sw, t + sw, a - hw - sw, a + hw + sw, PAVE)
	for r in dd.roads:
		var a := float(r.at); var f := minf(float(r.from), float(r.to)); var t := maxf(float(r.from), float(r.to))
		if String(r.axis) == "z": _r(img, org, CPX, a - hw, a + hw, f, t, ROAD)
		else: _r(img, org, CPX, f, t, a - hw, a + hw, ROAD)
	# lane line: dashes along each road, none inside another road
	var lane := Color("#f3e9b9")
	for r in dd.roads:
		var a := float(r.at); var f := minf(float(r.from), float(r.to)); var t := maxf(float(r.from), float(r.to))
		var p := f + 2.0
		while p < t - 2.0:
			var mid := p + 1.5
			var inside := false
			for o in dd.roads:
				if o == r or String(o.axis) == String(r.axis): continue
				if absf(mid - float(o.at)) < hw + 1.0 and a > minf(float(o.from), float(o.to)) - 1.0 and a < maxf(float(o.from), float(o.to)) + 1.0: inside = true
			if not inside:
				if String(r.axis) == "z": _r(img, org, CPX, a - 0.18, a + 0.18, p, p + 3.0, lane)
				else: _r(img, org, CPX, p, p + 3.0, a - 0.18, a + 0.18, lane)
			p += 6.0
	var pk: Dictionary = dd.park
	_r(img, org, CPX, pk.x0 - 1.0, pk.x1 + 1.0, pk.z0 - 1.0, pk.z1 + 1.0, Color("#d8d1c2"))
	_r(img, org, CPX, pk.x0, pk.x1, pk.z0, pk.z1, Color("#82c56f"))
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var gx := float(pk.x0) + 3.0
	while gx < float(pk.x1) - 2.0:
		var gz := float(pk.z0) + 3.0
		while gz < float(pk.z1) - 2.0:
			var tx := gx + rng.randf_range(-1.6, 1.6); var tz := gz + rng.randf_range(-1.6, 1.6)
			if Vector2(tx, tz).distance_to(Vector2(float(pk.fountain[0]), float(pk.fountain[1]))) > 6.0:
				_disc(img, org, CPX, tx + 0.5, tz + 0.5, 1.7, Color("#5d9f56")); _disc(img, org, CPX, tx, tz, 1.7, Color("#4f9248"))
			gz += 4.5
		gx += 4.5
	_disc(img, org, CPX, float(pk.fountain[0]), float(pk.fountain[1]), 4.0, Color("#ece6d6")); _disc(img, org, CPX, float(pk.fountain[0]), float(pk.fountain[1]), 3.2, Color("#6fb8dc"))
	var m4: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v4.json"))
	for l in m4.lots:
		_bld(img, org, CPX, float(l.x0), float(l.x1), float(l.z0), float(l.z1), _lot_colour(String(l.name), String(l.kind)), 0.5)
	core_tex = ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- the map inside the phone
func _w2s(p: Vector2, c: Control) -> Vector2: return (p - view_c) * view_s + c.size * 0.5

func _fit_view(c: Control) -> void:
	view_c = Vector2((ext_x.x + ext_x.y) * 0.5, (ext_z.x + ext_z.y) * 0.5)
	view_s = minf(c.size.x / (ext_x.y - ext_x.x), c.size.y / (ext_z.y - ext_z.x))

func _me() -> void:
	if player != null: view_c = Vector2(player.global_position.x, player.global_position.z)
	view_s = 2.0

func _zoom(f: float) -> void:
	view_s = clampf(view_s * f, 0.3, 8.0)
	if mapc != null: mapc.queue_redraw()

func _pbtn(t: String, ar: bool, bg: Color, sz: float) -> Button:
	var b := Button.new(); b.text = t; b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", int(sz * _pu)); b.add_theme_color_override("font_color", Color.WHITE); b.add_theme_color_override("font_pressed_color", Color.WHITE); b.add_theme_color_override("font_hover_color", Color.WHITE)
	if ar and _font != null: b.add_theme_font_override("font", _font); b.text_direction = Control.TEXT_DIRECTION_RTL; b.language = "ar"
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new(); sb.bg_color = bg if st == "normal" else bg.lightened(0.2); sb.set_corner_radius_all(int(10 * _pu)); b.add_theme_stylebox_override(st, sb)
	return b

# Builds the map UI into the phone's content area (below the app title). `box` is the content size, `on_fly` closes the phone when flight starts.
func build_in(parent: Control, box: Vector2, u: float, accent: Color, font: Font, on_fly: Callable) -> void:
	_pu = u; _accent = accent; _font = font
	var frame := Panel.new(); frame.position = Vector2(6 * u, 40 * u); frame.size = Vector2(box.x - 12 * u, box.y - 40 * u - 54 * u)
	var fs := StyleBoxFlat.new(); fs.bg_color = Color("#3f8fc0"); fs.set_corner_radius_all(int(14 * u)); fs.set_border_width_all(int(2 * u)); fs.border_color = accent; frame.add_theme_stylebox_override("panel", fs)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	parent.add_child(frame)
	mapc = Control.new(); mapc.size = frame.size; mapc.mouse_filter = Control.MOUSE_FILTER_STOP; mapc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mapc.draw.connect(_draw_view.bind(mapc)); mapc.gui_input.connect(_map_input); frame.add_child(mapc)
	_me()
	var names := [["+", false, 0], ["-", false, 1], ["أنا", true, 2], ["الكل", true, 3], ["سباق", true, 5], ["طيران", true, 4]]
	var bw := (box.x - 12 * u - 4 * u * 5) / 6.0; var by := box.y - 46 * u
	for i in names.size():
		var b := _pbtn(String(names[i][0]), bool(names[i][1]), accent.darkened(0.3) if i < 4 else accent.darkened(0.05), 15 if i < 2 else 13)
		b.position = Vector2(6 * u + i * (bw + 4 * u), by); b.size = Vector2(bw, 38 * u); parent.add_child(b)
		match int(names[i][2]):
			0: b.pressed.connect(func(): _zoom(1.5))
			1: b.pressed.connect(func(): _zoom(1.0 / 1.5))
			2: b.pressed.connect(func(): _me(); mapc.queue_redraw())
			3: b.pressed.connect(func(): _fit_view(mapc); mapc.queue_redraw())
			4:
				_flybtn_phone = b
				b.pressed.connect(func():
					if player != null and player.indoor: return
					_set_fly(true); on_fly.call())
			5: b.pressed.connect(func():
				var n2 := _net()
				if n2 != null and n2.on: n2.race_start(); mapc.queue_redraw())
	mapc.queue_redraw()

func _set_fly(on: bool) -> void:
	if player == null: return
	# inside a room the Fly button would take the player out through the walls while the interior state stays on
	# (district hidden, fog off, door prompts still in the room 300 m away): refuse, so the room stays a room
	if on and player.indoor: return
	player.set_fly(on)
	flybtn.visible = on; upbtn.visible = on; dnbtn.visible = on
	if not on: up_held = false; dn_held = false

func _map_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		view_c -= e.relative / view_s; mapc.queue_redraw()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom(1.25)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom(0.8)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			# tap a friend's dot: the first tap picks them, the second one moves us to their side (Marwan: go to a friend from the map)
			var hit := 0
			for h in _pl_hits:
				if (Vector2(h[1]) - e.position).length() <= 26.0 * _pu: hit = int(h[0]); break
			if hit == 0: _pl_pick = 0
			elif _pl_pick == hit: _teleport_to(hit)
			else: _pl_pick = hit
			if mapc != null: mapc.queue_redraw()

# move next to a friend in the session: two taps on their dot, so a stray tap never throws the player across the map
func _teleport_to(id: int) -> void:
	var net := _net()
	if net == null or not net.avatars.has(id) or player == null: return
	if player.indoor: return   # same reason: the map must not move the player out of a room
	var a: Node3D = net.avatars[id]
	if a == null or not is_instance_valid(a): return
	var p: Vector3 = a.global_position + Vector3(1.4, 0.1, 1.4)
	player.teleport(p)
	_pl_pick = 0

func _pin(c: Control, at: Vector2, tx: Texture2D, r: float) -> void:
	var cc := at - Vector2(0, r * 1.55)
	c.draw_colored_polygon(PackedVector2Array([at, cc + Vector2(-r * 0.8, r * 0.55), cc + Vector2(r * 0.8, r * 0.55)]), _accent.darkened(0.1))
	c.draw_circle(cc, r + 2.0, _accent.darkened(0.1)); c.draw_circle(cc, r, Color.WHITE)
	if tx != null: c.draw_texture_rect(tx, Rect2(cc - Vector2(r, r) * 0.82, Vector2(r, r) * 1.64), false)

func _draw_view(c: Control) -> void:
	if tex == null or player == null: return
	var ext := Rect2(_w2s(Vector2(ext_x.x, ext_z.x), c), Vector2(ext_x.y - ext_x.x, ext_z.y - ext_z.x) * view_s)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#3f8fc0"), true)
	c.draw_texture_rect(tex, ext, false)
	c.draw_texture_rect(core_tex, Rect2(_w2s(CORE.position, c), CORE.size * view_s), false)
	var r := 12.5 * _pu
	var near := view_s >= 1.0
	for mk in markers:
		var tx: Texture2D = _icon(String(mk.icon))
		if tx == null: continue
		var minor: bool = String(mk.icon) == "kiosk" or String(mk.icon) == "home"
		if not near and minor: continue
		var sp := _w2s(mk.p, c)
		if sp.x < -r or sp.y < -r * 3 or sp.x > c.size.x + r or sp.y > c.size.y + r * 3: continue
		if minor:   # houses and kiosks: a small round dot with the icon, so a dense old town stays readable
			var rm := r * 0.62
			c.draw_circle(sp, rm + 1.5, _accent.darkened(0.1)); c.draw_circle(sp, rm, Color.WHITE)
			c.draw_texture_rect(tx, Rect2(sp - Vector2(rm, rm) * 0.85, Vector2(rm, rm) * 1.7), false)
		else: _pin(c, sp, tx, r)
	for t in targets:
		var n: Node3D = t.node
		var tp := _w2s(Vector2(n.global_position.x, n.global_position.z), c)
		var tl: float = float(t.get("len", 0.0))     # long vehicles: the marker runs the whole set, not one point
		var lp := tp
		if tl > 0.0:
			var tdir: float = float(n.get("dir")) if n.get("dir") != null else float(t.get("dir", 1.0))
			if n.has_method("span"): tl = n.span()
			var te := _w2s(Vector2(n.global_position.x, n.global_position.z - tdir * tl), c)
			c.draw_line(tp, te, Color("#2b2b33"), 7.0 * _pu)
			c.draw_line(tp, te, Color("#ffd23f"), 4.0 * _pu)
			c.draw_circle(tp, 3.4 * _pu, Color("#2b2b33"))
			c.draw_circle(te, 3.4 * _pu, Color("#2b2b33"))
			lp = (tp + te) * 0.5
		else:
			c.draw_rect(Rect2(tp - Vector2(8, 8) * _pu, Vector2(16, 16) * _pu), Color("#ffd23f"), true)
			c.draw_rect(Rect2(tp - Vector2(8, 8) * _pu, Vector2(16, 16) * _pu), Color("#2b2b33"), false, 2.0)
		c.draw_string_outline(ThemeDB.fallback_font, lp + Vector2(11, 5) * _pu, String(t.label), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * _pu), 4, Color("#2b2b33"))
		c.draw_string(ThemeDB.fallback_font, lp + Vector2(11, 5) * _pu, String(t.label), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * _pu), Color.WHITE)
	var pp := _w2s(Vector2(player.global_position.x, player.global_position.z), c)
	var yaw: float = player.yaw if player != null else 0.0   # typed: player is declared as PlayerScript, so the string lookup bought nothing
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	c.draw_circle(pp, (13.0 + 5.0 * pulse) * _pu, Color(0.2, 0.55, 1.0, 0.22))
	_arrow(c, pp, yaw, 9.0 * _pu)
	_draw_players(c)
	_draw_race(c)
	# compass
	var cp := Vector2(c.size.x - 22 * _pu, 22 * _pu)
	c.draw_circle(cp, 14 * _pu, Color(1, 1, 1, 0.85)); c.draw_string(ThemeDB.fallback_font, cp + Vector2(-5, 5) * _pu, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * _pu), Color("#c0354f"))

# the other players in the same session, drawn where they are: colour and number match the capsules in the world
var _np: Node = null
var _pl_hits: Array = []   # [id, screen point] of the friend dots, filled while drawing
var _pl_pick := 0          # the friend picked on the map, waiting for the second tap
func _net() -> Node:
	if _np != null and is_instance_valid(_np): return _np
	_np = get_tree().root.find_child("NetPlay", true, false) if is_inside_tree() else null
	return _np

func map_players() -> Array:   # [id, world position] of everyone else in the session, empty when single player
	var out: Array = []
	var net := _net()
	if net == null or not net.on: return out
	for id in net.avatars:
		var a: Node3D = net.avatars[id]
		if a == null or not is_instance_valid(a): continue
		out.append([int(id), a.global_position])
	return out

func _draw_players(c: Control) -> void:
	var ps: Array = map_players()
	_pl_hits.clear()
	if ps.is_empty(): return
	var net := _net()
	var rr := 7.0 * _pu
	for p in ps:
		var wp: Vector3 = p[1]
		var sp := _w2s(Vector2(wp.x, wp.z), c)
		if sp.x < -rr or sp.y < -rr or sp.x > c.size.x + rr or sp.y > c.size.y + rr: continue
		var col: Color = net.player_colour(int(p[0])) if net != null else Color(0.30, 0.60, 0.95)
		var lb: String = net.player_name(int(p[0])) if net != null else "لاعب %d" % int(p[0])
		_pl_hits.append([int(p[0]), sp])
		if _pl_pick == int(p[0]):   # picked: a ring, so the second tap is clearly the one that moves us
			c.draw_arc(sp, rr + 5.0, 0.0, TAU, 24, Color(1, 1, 1, 0.95), 2.5)
		c.draw_circle(sp, rr + 2.0, Color(0.10, 0.10, 0.14, 0.85))
		c.draw_circle(sp, rr, col)
		c.draw_circle(sp, rr * 0.35, Color.WHITE)
		c.draw_string_outline(ThemeDB.fallback_font, sp + Vector2(11, 5) * _pu, lb, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * _pu), 4, Color("#2b2b33"))
		c.draw_string(ThemeDB.fallback_font, sp + Vector2(11, 5) * _pu, lb, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * _pu), Color.WHITE)
	if _pl_pick != 0:   # say what the next tap does, so nobody teleports by accident
		var nm: String = net.player_name(_pl_pick) if net != null else "لاعب"
		var bw := c.size.x * 0.86
		var box := Rect2(Vector2((c.size.x - bw) * 0.5, c.size.y - 50 * _pu), Vector2(bw, 38 * _pu))
		c.draw_rect(box, Color(0.09, 0.09, 0.13, 0.9), true)
		c.draw_rect(box, Color(1, 1, 1, 0.35), false, 1.5)
		c.draw_string(ThemeDB.fallback_font, box.position + Vector2(0, 25 * _pu), "اضغط مرة أخرى للانتقال إلى %s" % nm, HORIZONTAL_ALIGNMENT_CENTER, bw, int(12 * _pu), Color.WHITE)

# the mini-game target while a race is running: the fountain, ringed, with the countdown or the winner
func _draw_race(c: Control) -> void:
	var net := _net()
	if net == null or net.race.is_empty() or not bool(net.race.get("on", false)): return
	var tgt: Vector3 = net.race["target"]
	var sp := _w2s(Vector2(tgt.x, tgt.z), c)
	var rr := 11.0 * _pu
	c.draw_arc(sp, rr, 0.0, TAU, 28, Color("#ffd23f"), 3.0)
	c.draw_circle(sp, rr * 0.35, Color("#ffd23f"))
	var line: String = net.race_state()
	if line != "":
		c.draw_string_outline(ThemeDB.fallback_font, sp + Vector2(14, 5) * _pu, line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * _pu), 4, Color("#2b2b33"))
		c.draw_string(ThemeDB.fallback_font, sp + Vector2(14, 5) * _pu, line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * _pu), Color.WHITE)

func _icon(n: String) -> Texture2D:
	if not _icons.has(n):
		var path := "res://assets/ui/map_icons/map_%s.png" % n
		_icons[n] = load(path) if ResourceLoader.exists(path) else null
	return _icons[n]

func _arrow(c: Control, at: Vector2, yaw: float, r: float) -> void:
	var f := Vector2(-sin(yaw), -cos(yaw)); var n := Vector2(-f.y, f.x)
	var pts := PackedVector2Array([at + f * r * 1.6, at - f * r + n * r * 0.95, at - f * r * 0.35, at - f * r - n * r * 0.95])
	var o := PackedVector2Array(); for p in pts: o.append(at + (p - at) * 1.35)
	c.draw_colored_polygon(o, Color.WHITE); c.draw_colored_polygon(pts, Color("#2f7bff"))

func _open_map() -> void:
	if phone != null: phone.open(); phone.open_app("map")

func _finder_text() -> void:
	# nearest target: "Bus 85 m  <arrow>" where the arrow is relative to where the player looks. Hidden when close (you are there) or while the phone is open.
	var best := ""; var bd := 1e9
	if player == null: return
	var yaw: float = player.yaw if player != null else 0.0   # typed: player is declared as PlayerScript, so the string lookup bought nothing
	for t in targets:
		var n: Node3D = t.node
		var tl: float = float(t.get("len", 0.0))
		if tl > 0.0 and n.has_method("span"): tl = n.span()
		var tdir: float = float(n.get("dir")) if n.get("dir") != null else float(t.get("dir", 1.0))
		var d := Vector2(n.global_position.x - player.global_position.x, n.global_position.z - tdir * tl * 0.5 - player.global_position.z)
		var dist := d.length()
		if dist < bd and dist > 14.0:
			bd = dist
			var fwd := Vector2(-sin(yaw), -cos(yaw))
			var rt := Vector2(cos(yaw), -sin(yaw))
			var a := atan2(d.dot(rt), d.dot(fwd))
			var arrow := "^"
			if absf(a) > 2.36: arrow = "v"
			elif a > 0.79: arrow = ">"
			elif a < -0.79: arrow = "<"
			best = "%s  %d m  %s" % [t.label, int(dist), arrow]
	finder.text = best
	finder.visible = best != "" and not (phone != null and phone.is_open())

func _process(dt: float) -> void:
	if _flybtn_phone != null and is_instance_valid(_flybtn_phone) and player != null:
		var ind: bool = player.indoor   # Fly and go-to-friend are refused inside a room: grey the button so it does not look broken
		_flybtn_phone.disabled = ind; _flybtn_phone.modulate.a = 0.4 if ind else 1.0
	_finder_text()
	_t += dt
	if player != null:
		player.fly_vert = (1.0 if up_held else 0.0) - (1.0 if dn_held else 0.0)
	if mapc != null and is_instance_valid(mapc) and mapc.is_visible_in_tree():
		_t_draw += dt
		if _t_draw > 0.1: _t_draw = 0.0; mapc.queue_redraw()
