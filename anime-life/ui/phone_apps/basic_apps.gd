extends RefCounted
# Clock with a stopwatch, calculator and notes for the phone (offline). Each draws into the host's content node; the
# host owns the shell, the app list and the state these apps keep between visits (_page_clock, _calc_text, _notes).

static func clock(h, cw: float, ch: float) -> void:
	h._title("الساعة", cw)
	h._page_clock = h._lbl("", 46, Color.WHITE, false); h._page_clock.position = Vector2(0, 50 * h._u); h._page_clock.size = Vector2(cw, 64 * h._u); h.content.add_child(h._page_clock)
	h._page_date = h._lbl("", 16, Color(1, 1, 1, 0.85)); h._page_date.position = Vector2(0, 114 * h._u); h._page_date.size = Vector2(cw, 26 * h._u); h.content.add_child(h._page_date)
	var n: Label = h._lbl("مؤقت", 14, h._accent.lightened(0.3)); n.position = Vector2(0, 170 * h._u); n.size = Vector2(cw, 24 * h._u); h.content.add_child(n)
	h._sw_lbl = h._lbl("", 34, Color.WHITE, false); h._sw_lbl.position = Vector2(0, 196 * h._u); h._sw_lbl.size = Vector2(cw, 50 * h._u); h.content.add_child(h._sw_lbl)
	var go: Button = h._btn("إيقاف" if h._sw_run else "ابدأ", 16, h._accent); go.position = Vector2(cw * 0.1, 262 * h._u); go.size = Vector2(cw * 0.38, 44 * h._u)
	go.pressed.connect(func(): h._sw_run = not h._sw_run; go.text = "إيقاف" if h._sw_run else "ابدأ"); h.content.add_child(go)
	var rs: Button = h._btn("صفر", 16, Color(1, 1, 1, 0.15)); rs.position = Vector2(cw * 0.52, 262 * h._u); rs.size = Vector2(cw * 0.38, 44 * h._u)
	rs.pressed.connect(func(): h._sw_run = false; h._sw_t = 0.0; go.text = "ابدأ"; h._tick()); h.content.add_child(rs)

static func calc(h, cw: float, ch: float) -> void:
	h._calc_lbl = h._lbl(h._calc_text if h._calc_text != "" else "0", 30, Color.WHITE, false); h._calc_lbl.position = Vector2(8 * h._u, 10 * h._u); h._calc_lbl.size = Vector2(cw - 16 * h._u, 56 * h._u)
	h._calc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.content.add_child(h._calc_lbl)
	var keys := ["C", "(", ")", "/", "7", "8", "9", "*", "4", "5", "6", "-", "1", "2", "3", "+", "0", ".", "<", "="]
	var m: float = 8.0 * h._u; var bw: float = (cw - m * 5) / 4.0; var bh: float = minf(44.0 * h._u, (ch - 76.0 * h._u - m * 5) / 5.0)
	for i in keys.size():
		var k: String = keys[i]; var op: bool = k in ["/", "*", "-", "+", "="]
		var b: Button = h._btn(k, 18, h._accent if op else Color(1, 1, 1, 0.14), Color.WHITE, false)
		b.position = Vector2(m + (i % 4) * (bw + m), 72 * h._u + (i / 4) * (bh + m)); b.size = Vector2(bw, bh)
		b.pressed.connect(func(): calc_key(h, k)); h.content.add_child(b)

static func calc_key(h, k: String) -> void:
	if k == "C": h._calc_text = ""
	elif k == "<": h._calc_text = h._calc_text.substr(0, h._calc_text.length() - 1)
	elif k == "=":
		var e := Expression.new()
		if e.parse(h._calc_text) == OK:
			var v = e.execute([], null, false)
			if not e.has_execute_failed() and (v is float or v is int): h._calc_text = str(snappedf(float(v), 0.000001)).trim_suffix(".0")
			else: h._calc_text = ""
		else: h._calc_text = ""
	elif h._calc_text.length() < 18: h._calc_text += k
	h._calc_lbl.text = h._calc_text if h._calc_text != "" else "0"

static func notes(h, cw: float, ch: float) -> void:
	h._title("الملاحظات", cw)
	h._notes = TextEdit.new(); h._notes.position = Vector2(10 * h._u, 44 * h._u); h._notes.size = Vector2(cw - 20 * h._u, ch - 54 * h._u)
	h._notes.add_theme_font_size_override("font_size", int(15 * h._u)); h._notes.add_theme_font_override("font", h._font); h._notes.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	h._notes.add_theme_stylebox_override("normal", h._sb(Color(1, 1, 1, 0.1), 12 * h._u)); h._notes.add_theme_stylebox_override("focus", h._sb(Color(1, 1, 1, 0.14), 12 * h._u))
	h._notes.placeholder_text = "اكتب هنا"
	if FileAccess.file_exists("user://notes.txt"): h._notes.text = FileAccess.get_file_as_string("user://notes.txt")
	h._notes.text_changed.connect(func(): h.notes_changed())   # written while typing, not only when the page or the phone closes
	h.content.add_child(h._notes)

static func save_notes(h) -> void:
	var f := FileAccess.open("user://notes.txt", FileAccess.WRITE)
	if f != null: f.store_string(h._notes.text)
