extends RefCounted
# Weather, Calendar and Contacts for the phone (offline). Each draws into the host's content node; the host owns the shell and the app list.
const MONTHS := ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"]
const WD := ["أحد", "اثنين", "ثلاثاء", "أربعاء", "خميس", "جمعة", "سبت"]

# Weather: the game has no rain, so the sky is always fair; the temperature follows the in-game hour (DayNight.hour) and a 6-hour forecast follows the same curve.
static func temp_at(hour: float) -> int:
	return int(round(22.0 + 7.0 * sin((fposmod(hour, 24.0) - 9.0) / 24.0 * TAU)))
static func weather(h, cw: float, ch: float) -> void:
	h._title("الطقس", cw)
	var dn = h.get_tree().root.find_child("DayNight", true, false)
	var hr: float = dn.hour if dn != null else 12.0
	var night = hr < 5.5 or hr >= 19.0
	var cond = "صافٍ ليلا" if night else "مشمس"
	var t = h._lbl("%d°" % temp_at(hr), 64, Color.WHITE, false); t.position = Vector2(0, 46 * h._u); t.size = Vector2(cw, 80 * h._u); h.content.add_child(t)
	var c = h._lbl(cond, 18, Color(1, 1, 1, 0.9)); c.position = Vector2(0, 128 * h._u); c.size = Vector2(cw, 28 * h._u); h.content.add_child(c)
	var hl = h._lbl("اليوم، %02d:%02d بتوقيت اللعبة" % [int(hr), int(fmod(hr, 1.0) * 60.0)], 12, Color(1, 1, 1, 0.65)); hl.position = Vector2(0, 156 * h._u); hl.size = Vector2(cw, 22 * h._u); h.content.add_child(hl)
	var y = 196.0 * h._u
	for i in range(1, 7):
		var hh = fposmod(hr + i, 24.0)
		var row = Panel.new(); row.position = Vector2(10 * h._u, y); row.size = Vector2(cw - 20 * h._u, 34 * h._u); row.add_theme_stylebox_override("panel", h._sb(Color(1, 1, 1, 0.08), 10 * h._u)); h.content.add_child(row)
		var a = h._lbl("%02d:00" % int(hh), 14, Color.WHITE, false); a.position = Vector2(14 * h._u, 0); a.size = Vector2(60 * h._u, 34 * h._u); a.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; row.add_child(a)
		var b = h._lbl("صافٍ" if (hh >= 5.5 and hh < 19.0) else "صافٍ ليلا", 13, Color(1, 1, 1, 0.8)); b.position = Vector2(80 * h._u, 0); b.size = Vector2(row.size.x - 160 * h._u, 34 * h._u); b.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; row.add_child(b)
		var d = h._lbl("%d°" % temp_at(hh), 15, Color.WHITE, false); d.position = Vector2(row.size.x - 70 * h._u, 0); d.size = Vector2(56 * h._u, 34 * h._u); d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; row.add_child(d)
		y += 40 * h._u

# Calendar: month grid for the real date (the phone clock uses the real date); arrows change month, today is highlighted.
static func days_in(y: int, m: int) -> int:
	if m == 2: return 29 if (y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)) else 28
	return 30 if m in [4, 6, 9, 11] else 31
static func weekday_of(y: int, m: int, d: int) -> int:   # 0 = Sunday
	var t = [0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4]
	var yy = y - (1 if m < 3 else 0)
	return (yy + yy / 4 - yy / 100 + yy / 400 + t[m - 1] + d) % 7
static func calendar(h, cw: float, ch: float) -> void:
	h._title("التقويم", cw)
	var now: Dictionary = h._now()
	if h._cal_y == 0: h._cal_y = now.year; h._cal_m = now.month
	var y: int = h._cal_y; var m: int = h._cal_m
	var hd = h._lbl("%s %d" % [MONTHS[m - 1], y], 18, Color.WHITE); hd.position = Vector2(40 * h._u, 44 * h._u); hd.size = Vector2(cw - 80 * h._u, 32 * h._u); h.content.add_child(hd)
	for s in [-1, 1]:
		var ab = h._btn("‹" if s < 0 else "›", 20, Color(1, 1, 1, 0.12), Color.WHITE, false); ab.size = Vector2(34 * h._u, 32 * h._u)
		ab.position = Vector2(8 * h._u if s < 0 else cw - 42 * h._u, 44 * h._u)
		var sv: int = s
		ab.pressed.connect(func():
			h._cal_m += sv
			if h._cal_m < 1: h._cal_m = 12; h._cal_y -= 1
			if h._cal_m > 12: h._cal_m = 1; h._cal_y += 1
			h.open_app("calendar")); h.content.add_child(ab)
	var cell = (cw - 20 * h._u) / 7.0
	var gy = 86.0 * h._u
	for i in 7:
		var l = h._lbl(WD[i], 10, Color(1, 1, 1, 0.6)); l.position = Vector2(10 * h._u + (6 - i) * cell, gy); l.size = Vector2(cell, 20 * h._u); h.content.add_child(l)   # right-to-left: Sunday on the right
	gy += 24 * h._u
	var first = weekday_of(y, m, 1)
	for d in range(1, days_in(y, m) + 1):
		var idx = first + d - 1
		var col = idx % 7; var row = idx / 7
		var today: bool = (y == now.year and m == now.month and d == now.day)
		var p = Panel.new(); p.position = Vector2(10 * h._u + (6 - col) * cell + 2 * h._u, gy + row * (cell * 0.95) + 2 * h._u); p.size = Vector2(cell - 4 * h._u, cell * 0.95 - 4 * h._u)
		p.add_theme_stylebox_override("panel", h._sb(h._accent if today else Color(1, 1, 1, 0.06 if col != 6 else 0.12), 8 * h._u)); h.content.add_child(p)
		var dl = h._lbl(str(d), 13, Color.WHITE, false); dl.position = Vector2.ZERO; dl.size = p.size; dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; p.add_child(dl)
	var tb = h._btn("اليوم", 13, h._accent); tb.size = Vector2(cw * 0.3, 34 * h._u); tb.position = Vector2(cw * 0.35, ch - 48 * h._u)
	tb.pressed.connect(func(): h._cal_y = 0; h.open_app("calendar")); h.content.add_child(tb)

# Contacts: the same people as Messages and Calls, with a Call and a Message button each.
static func contacts(h, cw: float, ch: float) -> void:
	h._title("جهات الاتصال", cw)
	var y = 52.0 * h._u
	# players in this session first: add one as a friend, or call them. The real address book is never read.
	var net = h.get_tree().root.find_child("NetPlay", true, false)
	if net != null and net.on:
		if net.my_name == "": net.my_name = h.own_name
		var ttl = h._lbl("لاعبون في الجلسة", 12, Color(1, 1, 1, 0.7))
		ttl.position = Vector2(0, y); ttl.size = Vector2(cw, 22 * h._u); h.content.add_child(ttl); y += 26 * h._u
		for id in net.avatars:
			var nm: String = net.player_name(int(id))
			var row := Panel.new(); row.position = Vector2(10 * h._u, y); row.size = Vector2(cw - 20 * h._u, 52 * h._u); row.add_theme_stylebox_override("panel", h._sb(Color(1, 1, 1, 0.1), 12 * h._u)); h.content.add_child(row)
			var avp := Panel.new(); avp.position = Vector2(cw - 20 * h._u - 46 * h._u, 6 * h._u); avp.size = Vector2(40 * h._u, 40 * h._u)
			avp.add_theme_stylebox_override("panel", h._sb(h._accent.darkened(0.2), 20 * h._u)); row.add_child(avp)   # a Label has no "normal" stylebox: the circle was never drawn
			var av = h._lbl(nm.substr(0, 1), 18, Color.WHITE); av.position = Vector2.ZERO; av.size = avp.size; av.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; avp.add_child(av)
			var nl = h._lbl(nm, 16, Color.WHITE); nl.position = Vector2(cw * 0.34, 0); nl.size = Vector2(cw * 0.44 - 20 * h._u, 52 * h._u); nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; row.add_child(nl)
			var fr: bool = net.is_friend(nm)
			var fb = h._btn("صديق ✓" if fr else "إضافة", 11, Color(1, 1, 1, 0.16) if fr else h._accent.darkened(0.2)); fb.position = Vector2(6 * h._u, 10 * h._u); fb.size = Vector2(58 * h._u, 32 * h._u)
			fb.disabled = fr
			var nm2: String = nm
			fb.pressed.connect(func(): net.add_friend(nm2); h.open_app("contacts")); row.add_child(fb)
			var cb2 = h._btn("اتصال", 11, h._accent.darkened(0.2)); cb2.position = Vector2(68 * h._u, 10 * h._u); cb2.size = Vector2(52 * h._u, 32 * h._u)
			var pid: int = int(id)
			cb2.pressed.connect(func(): net.ring(pid); h._call_with = nm2; h._call_t = 0.0; h._call_t0 = Time.get_ticks_msec(); h.open_app("calls")); row.add_child(cb2)
			y += 60 * h._u
	for t in h.THREADS["messages"]:
		var nm: String = t[1]; var tid: String = t[0]
		var row = Panel.new(); row.position = Vector2(10 * h._u, y); row.size = Vector2(cw - 20 * h._u, 52 * h._u); row.add_theme_stylebox_override("panel", h._sb(Color(1, 1, 1, 0.1), 12 * h._u)); h.content.add_child(row)
		var avp := Panel.new(); avp.position = Vector2(cw - 20 * h._u - 46 * h._u, 6 * h._u); avp.size = Vector2(40 * h._u, 40 * h._u)
		avp.add_theme_stylebox_override("panel", h._sb(h._accent.darkened(0.2), 20 * h._u)); row.add_child(avp)
		var av = h._lbl(nm.substr(0, 1), 18, Color.WHITE); av.position = Vector2.ZERO; av.size = avp.size; av.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; avp.add_child(av)
		var n = h._lbl(nm, 16, Color.WHITE); n.position = Vector2(cw * 0.36, 0); n.size = Vector2(cw * 0.42 - 20 * h._u, 52 * h._u); n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; row.add_child(n)
		var cb = h._btn("اتصال", 11, h._accent.darkened(0.2)); cb.position = Vector2(6 * h._u, 10 * h._u); cb.size = Vector2(52 * h._u, 32 * h._u)
		cb.pressed.connect(func(): h._call_with = nm; h._call_t = 0.0; h._call_t0 = Time.get_ticks_msec(); h.open_app("calls")); row.add_child(cb)
		var mb = h._btn("رسالة", 11, Color(1, 1, 1, 0.18)); mb.position = Vector2(62 * h._u, 10 * h._u); mb.size = Vector2(52 * h._u, 32 * h._u)
		mb.pressed.connect(func(): h._th_view = "messages:" + tid; h.open_app("messages")); row.add_child(mb)
		y += 60 * h._u

# Credits (المطورون): developer, company and the game rights line. Both names are Marwan's own, per his request
# (2:45 PM Dec 4): developer and company are his name. The rights year follows the device clock, so it stays current.
const DEV_AR := "مروان محمد فتحي يونس"
const DEV_LATIN := "Marwan Muhammad Fathi Younes"
const BUG_FIXERS := ["أحمد محمد نوبي عصران", "معاذ ممدوح سيد أحمد"]
const COMPANY := "亗 Otaku Coder Studio 亗"
const COMPANY_PLAIN := "Otaku Coder Studio"
const SITE := "https://instant-qftyjprqhvyp-mwemarwan-1409.wix-site-host.com/"
static func credits(h, cw: float, ch: float) -> void:
	h._title("المطورون", cw)
	var y: float = 64.0 * h._u
	var cap1 = h._lbl("المطور", 13, Color(1, 1, 1, 0.6)); cap1.position = Vector2(0, y); cap1.size = Vector2(cw, 22 * h._u); h.content.add_child(cap1)
	y += 24 * h._u
	var n1 = h._lbl(DEV_AR, 22, Color.WHITE); n1.position = Vector2(0, y); n1.size = Vector2(cw, 36 * h._u); h.content.add_child(n1)
	y += 52 * h._u
	var cap2 = h._lbl("الشركة", 13, Color(1, 1, 1, 0.6)); cap2.position = Vector2(0, y); cap2.size = Vector2(cw, 22 * h._u); h.content.add_child(cap2)
	y += 24 * h._u
	var n2 = h._lbl(COMPANY, 20, Color.WHITE, false)
	var cf := FontVariation.new(); cf.base_font = ThemeDB.fallback_font; cf.fallbacks = [load("res://assets/fonts/DroidSansFallbackFull.ttf")]   # the default font has no 亗; Droid Sans Fallback does
	n2.add_theme_font_override("font", cf); n2.position = Vector2(0, y); n2.size = Vector2(cw, 36 * h._u); h.content.add_child(n2)
	y += 48 * h._u
	var nl = h._lbl(DEV_LATIN, 15, Color(1, 1, 1, 0.85), false); nl.position = Vector2(0, y); nl.size = Vector2(cw, 26 * h._u); h.content.add_child(nl)
	y += 44 * h._u
	var year: int = (h._now() as Dictionary).year
	var r1 = h._lbl("© %d %s، جميع الحقوق محفوظة" % [year, COMPANY_PLAIN], 14, Color(1, 1, 1, 0.9)); r1.position = Vector2(10 * h._u, y); r1.size = Vector2(cw - 20 * h._u, 44 * h._u); r1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(r1)
	y += 52 * h._u
	var r2 = h._lbl("© %d %s. All rights reserved." % [year, COMPANY_PLAIN], 12, Color(1, 1, 1, 0.7), false); r2.position = Vector2(10 * h._u, y); r2.size = Vector2(cw - 20 * h._u, 44 * h._u); r2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(r2)
	y += 56 * h._u
	var cap3 = h._lbl("الموقع", 13, Color(1, 1, 1, 0.6)); cap3.position = Vector2(0, y); cap3.size = Vector2(cw, 22 * h._u); h.content.add_child(cap3)
	y += 24 * h._u
	var wl = h._lbl(SITE.replace("qftyjprqhvyp-", "qftyjprqhvyp-\n"), 11, Color(0.6, 0.8, 1.0), false); wl.position = Vector2(22 * h._u, y); wl.size = Vector2(cw - 44 * h._u, 56 * h._u); wl.autowrap_mode = TextServer.AUTOWRAP_OFF; h.content.add_child(wl)
	var wb := Button.new(); wb.flat = true; wb.focus_mode = Control.FOCUS_NONE; wb.position = wl.position; wb.size = wl.size   # tap target over the link text
	wb.pressed.connect(func(): OS.shell_open(SITE)); h.content.add_child(wb)
	y += 72 * h._u
	var cap4 = h._lbl("المساهمون في تصحيح الأخطاء", 13, Color(1, 1, 1, 0.6)); cap4.position = Vector2(0, y); cap4.size = Vector2(cw, 22 * h._u); h.content.add_child(cap4)
	for nm in BUG_FIXERS:
		y += 34 * h._u
		var bl = h._lbl(nm, 18, Color.WHITE); bl.position = Vector2(0, y); bl.size = Vector2(cw, 30 * h._u); h.content.add_child(bl)
