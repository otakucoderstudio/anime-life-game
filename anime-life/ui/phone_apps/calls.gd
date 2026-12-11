extends RefCounted
# Calls app: pick a contact, a call screen with a running timer, end it and the call is logged.
# State stays on the phone host (h._call_with / _call_t / _call_t0 / _call_lbl) because closing the phone ends a call and the clock ticks in the host.
static func build(h, cw: float, ch: float, people: Array) -> void:
	var net = h.get_tree().root.find_child("NetPlay", true, false)
	if net != null and net.on and int(net.call_req) != 0:
		# a player in the session is ringing us: accept or refuse. No real phone call is made.
		h._title("مكالمة واردة", cw)
		var u: float = h._u
		var who: int = int(net.call_req)
		var nm: String = net.player_name(who)
		var nl = h._lbl(nm, 24, Color.WHITE); nl.position = Vector2(0, ch * 0.22); nl.size = Vector2(cw, 44 * u); h.content.add_child(nl)
		var sl = h._lbl("يتصل بك في اللعبة", 13, Color(1, 1, 1, 0.7)); sl.position = Vector2(0, ch * 0.22 + 48 * u); sl.size = Vector2(cw, 28 * u); h.content.add_child(sl)
		var ok = h._btn("قبول", 16, Color(0.20, 0.55, 0.32)); ok.position = Vector2(cw * 0.08, ch - 150 * u); ok.size = Vector2(cw * 0.38, 48 * u)
		ok.pressed.connect(func():
			net.answer_call(true)
			h._call_with = nm; h._call_t = 0.0; h._call_t0 = Time.get_ticks_msec(); h.open_app("calls")); h.content.add_child(ok)
		var no = h._btn("رفض", 16, Color(0.8, 0.2, 0.25)); no.position = Vector2(cw * 0.54, ch - 150 * u); no.size = Vector2(cw * 0.38, 48 * u)
		no.pressed.connect(func(): net.answer_call(false); h.open_app("calls")); h.content.add_child(no)
		return
	h._title("الاتصال", cw)
	var u: float = h._u
	if h._call_with != "":
		var nl = h._lbl(h._call_with, 24, Color.WHITE); nl.position = Vector2(0, ch * 0.22); nl.size = Vector2(cw, 44 * u); h.content.add_child(nl)
		h._call_lbl = h._lbl("00:00", 18, Color(1, 1, 1, 0.8), false); h._call_lbl.position = Vector2(0, ch * 0.22 + 52 * u); h._call_lbl.size = Vector2(cw, 30 * u); h.content.add_child(h._call_lbl)
		var en = h._btn("إنهاء", 16, Color(0.8, 0.2, 0.25)); en.position = Vector2(cw * 0.2, ch - 90 * u); en.size = Vector2(cw * 0.6, 48 * u)
		en.pressed.connect(func(): end(h)); h.content.add_child(en)
		return
	var y: float = 52.0 * u
	for t in people:
		var nm: String = t[1]
		var b = h._btn(nm, 15, Color(1, 1, 1, 0.1)); b.position = Vector2(10 * u, y); b.size = Vector2(cw - 20 * u, 44 * u)
		b.pressed.connect(func(): h._call_with = nm; h._call_t = 0.0; h._call_t0 = Time.get_ticks_msec(); h.open_app("calls")); h.content.add_child(b); y += 50 * u
	var rl = h._lbl("آخر المكالمات", 13, Color(1, 1, 1, 0.7)); rl.position = Vector2(0, y + 6 * u); rl.size = Vector2(cw, 24 * u); h.content.add_child(rl); y += 34 * u
	var log: Array = call_log(h); log.reverse()
	for e in log.slice(0, 5):
		var ll = h._lbl("%s  %s  %02d:%02d" % [String(e[0]), String(e[2]), int(e[1]) / 60, int(e[1]) % 60], 12, Color(1, 1, 1, 0.85)); ll.position = Vector2(0, y); ll.size = Vector2(cw, 24 * u); h.content.add_child(ll); y += 26 * u

static func call_log(h) -> Array:
	if FileAccess.file_exists("user://calls.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://calls.json"))
		if d is Array: return d
	return []

static func end(h) -> void:
	if h._call_with == "": return
	var log: Array = call_log(h); log.append([h._call_with, int(h._call_t), h._hm()])
	var f := FileAccess.open("user://calls.json", FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(log.slice(maxi(0, log.size() - 20))))
	h._call_with = ""; h._call_lbl = null
	if h._app == "calls": h.open_app("calls")
