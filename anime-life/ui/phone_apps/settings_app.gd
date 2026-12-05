extends RefCounted
# Settings app for the phone: phone look, graphics quality, font size and wallpaper. Split out of ui/phone_host.gd;
# the host owns the look list, the wallpaper browser flag and the layout.

func build(h, cw: float, ch: float) -> void:
	if h._wp_browse != "": h.WALL.browser(h, cw, ch); return
	h._title("الإعدادات", cw)
	var n = h._lbl("شكل الهاتف", 14, Color(1, 1, 1, 0.8)); n.position = Vector2(0, 60 * h._u); n.size = Vector2(cw, 24 * h._u); h.content.add_child(n)
	var nm = h._lbl(h.look_name(), 16, Color.WHITE, false); nm.position = Vector2(0, 100 * h._u); nm.size = Vector2(cw, 30 * h._u); h.content.add_child(nm)
	for d in [-1, 1]:
		var b = h._btn(">" if d > 0 else "<", 20, h._accent, Color.WHITE, false); b.position = Vector2(cw * (0.7 if d > 0 else 0.1), 140 * h._u); b.size = Vector2(cw * 0.2, 44 * h._u)
		b.pressed.connect(func():
			if h._looks.size() == 0: return
			h._li = (h._li + d + h._looks.size()) % h._looks.size(); h._apply_look(); h._layout()
			h._app = "settings"; h.open_app("settings")); h.content.add_child(b)

	# graphics quality: the same tiers as the Quality button (Economy, Balanced, High), now inside the phone
	var ql = h._lbl("جودة الرسوم", 14, Color(1, 1, 1, 0.8)); ql.position = Vector2(0, 214 * h._u); ql.size = Vector2(cw, 24 * h._u); h.content.add_child(ql)
	var qn = h._lbl("", 16, Color.WHITE, false); qn.position = Vector2(0, 250 * h._u); qn.size = Vector2(cw, 30 * h._u); h.content.add_child(qn)
	var qd = h._lbl("", 11, Color(1, 1, 1, 0.7), false); qd.position = Vector2(8 * h._u, 296 * h._u); qd.size = Vector2(cw - 16 * h._u, 60 * h._u); qd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(qd)
	var refresh := func():
		var c: Dictionary = Quality.cfg()
		qn.text = String(c.name)
		qd.text = "Shadows %s | View %d m | Outline %s | Resolution %s" % ["on" if c.shadows else "off", int(c.draw_dist), "on" if c.outline else "off", ("%dp" % int(c.render_h)) if int(c.render_h) > 0 else "native"]
		if int(c.get("msaa", 0)) > 0: qd.text += " | MSAA %dx| Shadow map %d" % [int(c.msaa), int(c.get("shadow_size", 2048))]
	refresh.call()
	for d in [-1, 1]:
		var qb = h._btn(">" if d > 0 else "<", 20, h._accent, Color.WHITE, false); qb.position = Vector2(cw * (0.7 if d > 0 else 0.1), 244 * h._u); qb.size = Vector2(cw * 0.2, 44 * h._u)
		qb.pressed.connect(func():
			Quality.pick((Quality.tier + d + Quality.CYCLE) % Quality.CYCLE); refresh.call()); h.content.add_child(qb)
	# people on the street: his own count, which wins over the quality tier
	var pl = h._lbl("عدد الناس", 14, Color(1, 1, 1, 0.8)); pl.position = Vector2(0, 372 * h._u); pl.size = Vector2(cw, 24 * h._u); h.content.add_child(pl)
	var pn = h._lbl("", 16, Color.WHITE, false); pn.position = Vector2(0, 408 * h._u); pn.size = Vector2(cw, 30 * h._u); h.content.add_child(pn)
	var prefresh := func(): pn.text = Quality.people_label()
	prefresh.call()
	for d in [-1, 1]:
		var pb = h._btn(">" if d > 0 else "<", 20, h._accent, Color.WHITE, false); pb.position = Vector2(cw * (0.7 if d > 0 else 0.1), 402 * h._u); pb.size = Vector2(cw * 0.2, 44 * h._u)
		var pd: int = d
		pb.pressed.connect(func():
			var cur: int = Quality.people if Quality.people >= 0 else Quality._people_for_tier()
			Quality.people_pick((cur + pd + Quality.PEOPLE_LABELS.size()) % Quality.PEOPLE_LABELS.size())
			prefresh.call()); h.content.add_child(pb)
	# the one-line frame line: ms, fps, draws, triangles, tier. Off unless he turns it on.
	var fl = h._lbl("مؤشر الأداء", 14, Color(1, 1, 1, 0.8)); fl.position = Vector2(0, 462 * h._u); fl.size = Vector2(cw, 24 * h._u); h.content.add_child(fl)
	var fn = h._lbl("", 16, Color.WHITE, false); fn.position = Vector2(0, 498 * h._u); fn.size = Vector2(cw, 30 * h._u); h.content.add_child(fn)
	var frefresh := func(): fn.text = "مُفعّل" if Quality.perf_overlay else "مُعطّل"
	frefresh.call()
	for d in [-1, 1]:
		var fb = h._btn(">" if d > 0 else "<", 20, h._accent, Color.WHITE, false); fb.position = Vector2(cw * (0.7 if d > 0 else 0.1), 492 * h._u); fb.size = Vector2(cw * 0.2, 44 * h._u)
		fb.pressed.connect(func():
			Quality.perf_pick(not Quality.perf_overlay)
			frefresh.call()); h.content.add_child(fb)
	h.WALL.rows(h, cw, 552 * h._u)   # font size + wallpaper (ui/phone_apps/wallpaper.gd)
