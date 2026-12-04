extends RefCounted
# Local multiplayer panel: host or join a friend over a Wi-Fi hotspot. The network node lives in the world (world/net_play.gd).
# Holding hands and carrying live here too: a row per connected friend, and a request from a friend waits here for an answer.
# what the panel draws from: an incoming request, who we are linked to, how many friends are on. A change means redraw.
static func _sig(net) -> String:
	return "%s|%d|%s|%d|%d|%s" % [str(net.req_in), int(net.link_with), String(net.link_mode), net.avatars.size(), int(net.req_out), net.race_state()]

static func build(h, cw: float, ch: float) -> void:
	h._title("لعب محلي", cw)
	var u: float = h._u
	var net = h.get_tree().root.find_child("NetPlay", true, false)
	var live: bool = net != null and net.on
	if net != null and not live: net.scan()   # listen for hosts shouting on the LAN while this panel is open
	var st = h._lbl(net.status() if net != null else "الخدمة غير جاهزة", 13, Color(1, 1, 1, 0.85))
	st.position = Vector2(10 * u, 38 * u); st.size = Vector2(cw - 20 * u, 44 * u); st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(st)
	var normal_hint := "نفس شبكة الواي فاي أو نقطة اتصال الجوال.\nالمضيف يضغط استضافة، والثاني يكتب عنوانه ويضغط انضمام."
	var bad: bool = net != null and net.hint() != ""
	var info = h._lbl(net.hint() if bad else normal_hint, 11 if not bad else 10.5, Color(1, 0.62, 0.5) if bad else Color(1, 1, 1, 0.6))
	info.position = Vector2(10 * u, 84 * u); info.size = Vector2(cw - 20 * u, 68 * u); info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(info)
	var dy: float = 46.0 if bad else 0.0   # the failure text is longer: push the field and the buttons down instead of drawing over them
	if net != null:
		# the panel does not rebuild while a join is running (that would drop the field), so poll the state once a second
		h._net_sig = _sig(net)
		var tm := Timer.new(); tm.wait_time = 1.0; tm.autostart = true
		tm.timeout.connect(func():
			if net.failed and not h._net_fail:
				h._net_fail = true; h.open_app("net"); return   # redraw once so the longer failure text gets its own room
			if _sig(net) != h._net_sig:
				h.open_app("net"); return   # a request arrived, was answered, or the friend list changed: redraw the panel
			if is_instance_valid(st): st.text = net.status()
			if is_instance_valid(info):
				var b2: bool = net.hint() != ""
				info.text = net.hint() if b2 else normal_hint
				info.add_theme_color_override("font_color", Color(1, 0.62, 0.5) if b2 else Color(1, 1, 1, 0.6)))
		h.content.add_child(tm)
	# Address field. Tapping it opens the Android keyboard (DisplayServer) and an in-phone number pad, so joining never depends on the IME.
	var ip := LineEdit.new(); ip.placeholder_text = "عنوان المضيف، مثل 192.168.43.1"; ip.text = String(h._net_ip)
	ip.virtual_keyboard_enabled = true; ip.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	ip.caret_blink = true; ip.clear_button_enabled = true
	ip.position = Vector2(10 * u, (136 + dy) * u); ip.size = Vector2(cw - 20 * u, 36 * u)
	ip.add_theme_font_size_override("font_size", int(13 * u)); h.content.add_child(ip)
	ip.text_changed.connect(func(t: String): h._net_ip = t)
	# the number pad lives in the screen and is shown by tapping the field; it never rebuilds the panel, so focus and the IME stay put
	var pad := Control.new(); pad.position = Vector2(10 * u, (420 + dy) * u); pad.size = Vector2(cw - 20 * u, 4 * 44 * u)
	# the pad is only for typing an address before joining: left on over the session panel it drew its keys across the
	# colour swatches and the friend rows (Marwan: "the screen layout is jumbled/overlapping")
	pad.visible = h._net_kb and not live; h.content.add_child(pad)
	var padv = h._lbl("لوحة أرقام: اكتب عنوان المضيف ثم انضمام", 11, Color(1, 1, 1, 0.55)); padv.position = Vector2(0, 0); padv.size = Vector2(cw - 20 * u, 20 * u); pad.add_child(padv)
	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"]
	var kw := (cw - 20 * u - 2 * 8 * u) / 3.0
	for i in keys.size():
		var kd: String = keys[i]
		var kb = h._btn(kd, 18, Color(1, 1, 1, 0.12)); kb.position = Vector2((i % 3) * (kw + 8 * u), 24 * u + (i / 3) * 44 * u); kb.size = Vector2(kw, 38 * u)
		kb.pressed.connect(func():
			var t: String = ip.text
			if kd == "⌫": t = t.substr(0, maxi(0, t.length() - 1))
			elif t.length() < 15: t += kd
			ip.text = t; ip.caret_column = t.length(); h._net_ip = t)
		pad.add_child(kb)
	ip.focus_entered.connect(func():
		h._net_kb = true; pad.visible = true
		DisplayServer.virtual_keyboard_show(ip.text, Rect2(ip.global_position, ip.size), DisplayServer.KEYBOARD_TYPE_NUMBER_DECIMAL, 15))
	ip.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			h._net_kb = true; pad.visible = true
			DisplayServer.virtual_keyboard_show(ip.text, Rect2(ip.global_position, ip.size), DisplayServer.KEYBOARD_TYPE_NUMBER_DECIMAL, 15))
	var bh := 40.0 * u
	var host_b = h._btn("استضافة", 15, Color(0.20, 0.55, 0.32)); host_b.position = Vector2(10 * u, (184 + dy) * u); host_b.size = Vector2((cw - 26 * u) * 0.5, bh)
	host_b.pressed.connect(func(): h._net_kb = false; DisplayServer.virtual_keyboard_hide(); net.host(); h.open_app("net")); h.content.add_child(host_b)
	var join_b = h._btn("انضمام", 15, Color(0.20, 0.42, 0.62)); join_b.position = Vector2(16 * u + (cw - 26 * u) * 0.5, (184 + dy) * u); join_b.size = Vector2((cw - 26 * u) * 0.5, bh)
	join_b.pressed.connect(func():
		h._net_ip = ip.text; h._net_fail = false; h._net_kb = false; DisplayServer.virtual_keyboard_hide(); net.join(ip.text.strip_edges()); h.open_app("net")); h.content.add_child(join_b)
	var out_b = h._btn("خروج", 14, Color(1, 1, 1, 0.14)); out_b.position = Vector2(10 * u, (232 + dy) * u); out_b.size = Vector2((cw - 26 * u) * 0.5, bh)
	out_b.pressed.connect(func(): net.leave(); h.open_app("net")); h.content.add_child(out_b)
	var rf = h._btn("تحديث", 14, Color(1, 1, 1, 0.14)); rf.position = Vector2(16 * u + (cw - 26 * u) * 0.5, (232 + dy) * u); rf.size = Vector2((cw - 26 * u) * 0.5, bh)
	rf.pressed.connect(func(): if net != null and not live: net.scan(); h.open_app("net")); h.content.add_child(rf)
	if not live:
		# quick connect: rooms seen on this network, tap one to join
		var hy: float = 280.0 + dy
		var found = h._lbl(("غرف قريبة (%d):" % net.hosts.size()) if net.hosts.size() > 0 else "لا توجد غرف قريبة بعد… (اضغط تحديث)", 12, Color(1, 1, 1, 0.7))
		found.position = Vector2(10 * u, hy * u); found.size = Vector2(cw - 20 * u, 24 * u); h.content.add_child(found)
		hy += 28.0
		for hip in net.hosts.keys():
			var hh: Dictionary = net.hosts[hip]
			var b = h._btn("%s — %d لاعب" % [String(hh["name"]), int(hh["players"])], 13, Color(0.20, 0.42, 0.62))
			b.position = Vector2(10 * u, hy * u); b.size = Vector2(cw - 20 * u, 36 * u)
			var addr: String = String(hip)
			b.pressed.connect(func(): net.join(addr); h.open_app("net")); h.content.add_child(b)
			hy += 42.0
		return
	# hosting: the address the friend types, big, with every local IPv4 so a wrong network is obvious
	if net.role == "host":
		var ip0: String = net.host_ip()
		var ips: Array = net.local_ips()
		var ttl = h._lbl("عنوان الاستضافة", 12, Color(1, 1, 1, 0.6))
		ttl.position = Vector2(10 * u, 278 * u); ttl.size = Vector2(cw - 20 * u, 20 * u); h.content.add_child(ttl)
		var big = h._lbl(ip0 if ip0 != "" else "لا يوجد عنوان شبكة", 30, Color(1, 0.92, 0.55), false)
		big.position = Vector2(10 * u, 300 * u); big.size = Vector2(cw - 20 * u, 44 * u); h.content.add_child(big)
		var hint = h._lbl("اكتب هذا العنوان في جهاز صديقك ثم اضغط انضمام. المنفذ %d" % net.PORT, 11, Color(1, 1, 1, 0.7))
		hint.position = Vector2(10 * u, 346 * u); hint.size = Vector2(cw - 20 * u, 34 * u); hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(hint)
		if ips.size() > 1:
			var oth = h._lbl("عناوين أخرى على هذا الجهاز: " + ", ".join(PackedStringArray(ips.slice(1))), 11, Color(1, 1, 1, 0.5))
			oth.position = Vector2(10 * u, 382 * u); oth.size = Vector2(cw - 20 * u, 30 * u); oth.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(oth)
		var rmn = h._lbl("اسم الغرفة: %s" % net.room, 11, Color(1, 1, 1, 0.5))
		rmn.position = Vector2(10 * u, 414 * u); rmn.size = Vector2(cw - 20 * u, 22 * u); h.content.add_child(rmn)
	# your colour: what the others see over your avatar (item 1). Tapping a swatch sends it to everyone in the session.
	var cyc: float = 444.0 * u
	var cl = h._lbl("لون شخصيتك", 11, Color(1, 1, 1, 0.6)); cl.position = Vector2(10 * u, cyc + 4 * u); cl.size = Vector2(62 * u, 22 * u); h.content.add_child(cl)
	for i in net.PALETTE.size():
		var col: Color = net.PALETTE[i]
		var picked: bool = col.to_html(false) == net.my_col.to_html(false)
		var sw = h._btn("✓" if picked else "", 13, col, Color.WHITE); sw.position = Vector2((76 + i * 30) * u, cyc); sw.size = Vector2(26 * u, 26 * u)
		sw.pressed.connect(func(): net.set_colour(col); h.open_app("net")); h.content.add_child(sw)
	# a friend asked to hold hands or to carry: only we can accept it
	if not net.req_in.is_empty():
		var from_id: int = int(net.req_in["from"])
		var what: String = "يمسك يدك" if String(net.req_in["mode"]) == "hand" else "يحملک"
		var rq = h._lbl("لاعب %d %s" % [from_id, what], 13, Color(1, 0.92, 0.55))
		rq.position = Vector2(10 * u, 472 * u); rq.size = Vector2(cw - 20 * u, 28 * u); h.content.add_child(rq)
		var yes = h._btn("قبول", 14, Color(0.20, 0.55, 0.32)); yes.position = Vector2(10 * u, 504 * u); yes.size = Vector2((cw - 26 * u) * 0.5, 38 * u)
		yes.pressed.connect(func(): net.answer(true); h.open_app("net")); h.content.add_child(yes)
		var no = h._btn("رفض", 14, Color(1, 1, 1, 0.14)); no.position = Vector2(16 * u + (cw - 26 * u) * 0.5, 504 * u); no.size = Vector2((cw - 26 * u) * 0.5, 38 * u)
		no.pressed.connect(func(): net.answer(false); h.open_app("net")); h.content.add_child(no)
		return
	# we are linked: say with whom and offer to let go
	if net.link_with != 0:
		var other: int = int(net.link_with)
		var line: String = ("تحمل لاعب %d" % other) if net.link_mode == "carry" else ("ماسك يد لاعب %d" % other)
		var lk = h._lbl(line, 13, Color(1, 1, 1, 0.9))
		lk.position = Vector2(10 * u, 472 * u); lk.size = Vector2(cw - 20 * u, 28 * u); h.content.add_child(lk)
		var rl = h._btn("إفلات", 14, Color(0.55, 0.30, 0.30)); rl.position = Vector2(10 * u, 504 * u); rl.size = Vector2(cw - 20 * u, 38 * u)
		rl.pressed.connect(func(): net.release(); h.open_app("net")); h.content.add_child(rl)
		return
	# free: one row per friend, hold hands or carry
	var y: float = 472.0
	for id in net.avatars.keys():
		var who: int = int(id)
		var nm = h._lbl("لاعب %d" % who, 12, Color(1, 1, 1, 0.8))
		nm.position = Vector2(10 * u, y * u); nm.size = Vector2((cw - 20 * u) * 0.42, 32 * u); h.content.add_child(nm)
		var hd = h._btn("يد", 13, Color(0.20, 0.42, 0.62)); hd.position = Vector2(10 * u + (cw - 20 * u) * 0.44, y * u); hd.size = Vector2((cw - 20 * u) * 0.26, 32 * u)
		hd.pressed.connect(func(): net.ask(who, "hand"); h.open_app("net")); h.content.add_child(hd)
		var cy = h._btn("حمل", 13, Color(0.48, 0.36, 0.62)); cy.position = Vector2(10 * u + (cw - 20 * u) * 0.72, y * u); cy.size = Vector2((cw - 20 * u) * 0.26, 32 * u)
		cy.pressed.connect(func(): net.ask(who, "carry"); h.open_app("net")); h.content.add_child(cy)
		y += 40.0
		if y > 600.0:
			var more = h._lbl("وآخرون في الجلسة: %d" % (net.avatars.size() - 6), 11, Color(1, 1, 1, 0.55))
			more.position = Vector2(10 * u, y * u); more.size = Vector2(cw - 20 * u, 22 * u); h.content.add_child(more)
			break
