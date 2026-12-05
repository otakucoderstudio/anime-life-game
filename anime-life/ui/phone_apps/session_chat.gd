extends RefCounted
# Session chat for the phone: the players connected right now. Quick phrases, emoji and the phone's own Arabic keyboard
# (no system IME, which has not been tested on Marwan's phone). Split out of ui/phone_host.gd.

# Quick phrases and emoji, nothing typed with a keyboard, so it works with one hand. Each line also appears over the
# sender's head in the world for a few seconds.
const NET_PHRASES := ["سلام", "تعال هنا", "استنى شوية", "شكرا", "هههه", "يلا نمشي"]
# free typing on the phone's own keyboard, the same idea as the number pad for the host address:
# no dependence on the Android IME, which has not been tested on Marwan's phone. Arabic layout, RTL.
const AR_ROWS := [["ض", "ص", "ث", "ق", "ف", "غ", "ع", "ه", "خ", "ح", "ج", "د"],
	["ش", "س", "ي", "ب", "ل", "ا", "ت", "ن", "م", "ك", "ط"],
	["ئ", "ء", "ؤ", "ر", "لا", "ى", "ة", "و", "ز", "ظ"]]
const NET_EMOJI := ["grin", "laugh", "heart", "thumbs", "wow", "sad", "wave"]   # Hotaru's coloured set

func build(h, cw: float, ch: float) -> void:
	var net = h.get_tree().root.find_child("NetPlay", true, false)
	h._title("لاعبون في الجلسة", cw)
	var back = h._btn("<", 16, Color(1, 1, 1, 0.12), Color.WHITE, false); back.position = Vector2(8 * h._u, 8 * h._u); back.size = Vector2(36 * h._u, 30 * h._u)
	back.pressed.connect(func(): h._th_view = ""; h.open_app("chat")); h.content.add_child(back)
	if net == null or not net.on:
		var off = h._lbl("لست في جلسة. افتح لعب محلي واستضف أو انضم.", 12, Color(1, 1, 1, 0.7)); off.position = Vector2(10 * h._u, 52 * h._u); off.size = Vector2(cw - 20 * h._u, 60 * h._u); off.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(off)
		return
	var ry: float = ch - 4 * 40 * h._u - 6 * h._u
	var log: Array = net.chat_log.slice(maxi(0, net.chat_log.size() - 6))
	var yy = 52.0 * h._u
	if log.is_empty():
		var hint = h._lbl("لا رسائل بعد. اضغط سلام أو إيموجي، ويظهر فوق رأسك للاعبين.", 12, Color(1, 1, 1, 0.6)); hint.position = Vector2(10 * h._u, yy); hint.size = Vector2(cw - 20 * h._u, 60 * h._u); hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(hint)
	for e in log:
		var me: bool = int(e["who"]) == h.multiplayer.get_unique_id()
		var txt: String = String(e["text"])
		var em: String = net.emoji_of(txt)
		var line: String = txt if me else "%s: %s" % [net.player_name(int(e["who"])), txt]
		if em != "": line = "" if me else "%s:" % net.player_name(int(e["who"]))
		var bl = h._lbl(line, 12, Color.WHITE if me else Color(1, 1, 1, 0.92)); bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var bw := cw * 0.72
		var pn = Panel.new(); pn.add_theme_stylebox_override("panel", h._sb(h._accent.darkened(0.2) if me else Color(1, 1, 1, 0.14), 12 * h._u))
		pn.size = Vector2(bw, 42 * h._u); pn.position = Vector2(cw - bw - 8 * h._u if me else 8 * h._u, yy); h.content.add_child(pn)
		bl.position = pn.position + Vector2(6 * h._u, 2 * h._u); bl.size = Vector2(bw - 12 * h._u, 38 * h._u); h.content.add_child(bl)
		if em != "" and net.emoji_tex.has(em):   # the coloured emoji picture, at text height inside the bubble
			var tr := TextureRect.new(); tr.texture = net.emoji_tex[em]; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.size = Vector2(34 * h._u, 34 * h._u); tr.position = pn.position + Vector2(6 * h._u, 4 * h._u); h.content.add_child(tr)
		yy += 48 * h._u
	for i in NET_PHRASES.size():
		var ph: String = NET_PHRASES[i]
		var q = h._btn(ph, 12, h._accent.darkened(0.1)); q.position = Vector2(10 * h._u + (i % 2) * ((cw - 20 * h._u) * 0.5 + 2 * h._u), ry + (i / 2) * 40 * h._u); q.size = Vector2((cw - 24 * h._u) * 0.5, 34 * h._u)
		q.pressed.connect(func(): net.say(ph); h.open_app("chat")); h.content.add_child(q)
	# free typing: the on-screen keyboard, no system IME needed
	var tw = h._btn("كتابة حرة", 12, Color(1, 1, 1, 0.16)); tw.position = Vector2(cw * 0.5 - (cw * 0.26) * 0.5, ry - 36 * h._u); tw.size = Vector2(cw * 0.26, 30 * h._u)
	tw.pressed.connect(func(): h._th_view = "chat:type"; h.open_app("chat")); h.content.add_child(tw)
	# shared emotes: both phones see the wave or the dance, so a friend can answer one back
	var wv = h._btn("تلويح", 12, Color(0.48, 0.36, 0.62)); wv.position = Vector2(10 * h._u, ry - 36 * h._u); wv.size = Vector2(cw * 0.22, 30 * h._u)
	wv.pressed.connect(func(): if net != null: net.emote("wave"); h.open_app("chat")); h.content.add_child(wv)
	var dn = h._btn("رقص", 12, Color(0.48, 0.36, 0.62)); dn.position = Vector2(cw - 10 * h._u - cw * 0.22, ry - 36 * h._u); dn.size = Vector2(cw * 0.22, 30 * h._u)
	dn.pressed.connect(func(): if net != null: net.emote("dance"); h.open_app("chat")); h.content.add_child(dn)
	var ey: float = ry + 3 * 40 * h._u + 4 * h._u
	for i in NET_EMOJI.size():
		var em: String = NET_EMOJI[i]
		var eb = h._btn("", 20, Color(1, 1, 1, 0.12), Color.WHITE, false); eb.position = Vector2(10 * h._u + i * ((cw - 20 * h._u) / 7.0), ey); eb.size = Vector2((cw - 20 * h._u) / 7.0 - 4 * h._u, 38 * h._u)
		if net.emoji_tex.has(em):
			eb.icon = net.emoji_tex[em]; eb.expand_icon = true; eb.add_theme_constant_override("icon_max_width", int(30 * h._u))
		eb.pressed.connect(func(): net.say_emoji(em); h.open_app("chat")); h.content.add_child(eb)

# Free typing: the message is written on the phone's own keyboard and sent when the player taps إرسال.
func type_page(h, cw: float, ch: float) -> void:
	var net = h.get_tree().root.find_child("NetPlay", true, false)
	h._title("اكتب رسالة", cw)
	var back = h._btn("<", 16, Color(1, 1, 1, 0.12), Color.WHITE, false); back.position = Vector2(8 * h._u, 8 * h._u); back.size = Vector2(36 * h._u, 30 * h._u)
	back.pressed.connect(func(): h._th_view = "chat:net"; h.open_app("chat")); h.content.add_child(back)
	# what has been typed so far
	var box = Panel.new(); box.position = Vector2(10 * h._u, 52 * h._u); box.size = Vector2(cw - 20 * h._u, 56 * h._u); box.add_theme_stylebox_override("panel", h._sb(Color(1, 1, 1, 0.1), 12 * h._u)); h.content.add_child(box)
	var shown: String = h._say_txt if h._say_txt != "" else "اكتب هنا…"
	var tl = h._lbl(shown, 15, Color.WHITE if h._say_txt != "" else Color(1, 1, 1, 0.45)); tl.position = Vector2(8 * h._u, 4 * h._u); tl.size = Vector2(cw - 36 * h._u, 48 * h._u)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tl.text_direction = Control.TEXT_DIRECTION_RTL; box.add_child(tl)
	# the keys: laid out from the bottom up like a real keyboard, so they fit whatever the phone screen height is
	var kw = (cw - 12 * h._u) / 12.0
	var kh = 44.0 * h._u
	var gap = 6.0 * h._u
	var y = ch - 22 * h._u - kh
	var sd = h._btn("إرسال", 16, Color(0.20, 0.55, 0.32)); sd.position = Vector2(cw * 0.12, y); sd.size = Vector2(cw * 0.76, kh + 4 * h._u)
	sd.pressed.connect(func():
		var t: String = h._say_txt.strip_edges()
		h._say_txt = ""
		if t != "" and net != null: net.say(t)
		h._th_view = "chat:net"; h.open_app("chat")); h.content.add_child(sd)
	y -= kh + gap
	var sp = h._btn("مسافة", 15, Color(1, 1, 1, 0.12)); sp.position = Vector2(cw * 0.12, y); sp.size = Vector2(cw * 0.76, kh)
	sp.pressed.connect(func(): key(h, " ")); h.content.add_child(sp)
	y -= kh + gap
	var extra := ["أ", "إ", "آ", "؟", "،", "!", "حذف"]
	for i in extra.size():
		var ch3: String = extra[i]
		var eb = h._btn(ch3, 15 if ch3 != "حذف" else 14, Color(0.8, 0.2, 0.25) if ch3 == "حذف" else Color(1, 1, 1, 0.12), Color.WHITE, false)
		eb.position = Vector2(6 * h._u + i * kw, y); eb.size = Vector2(kw - 3, kh)
		eb.pressed.connect(func(): key(h, ch3)); h.content.add_child(eb)
	for r in range(AR_ROWS.size() - 1, -1, -1):
		var row: Array = AR_ROWS[r]
		y -= kh + gap
		for i in row.size():
			var ch2: String = String(row[i])
			var kb = h._btn(ch2, 17, Color(1, 1, 1, 0.12), Color.WHITE, false)
			kb.position = Vector2(6 * h._u + i * kw, y); kb.size = Vector2(kw - 3, kh)
			kb.pressed.connect(func(): key(h, ch2)); h.content.add_child(kb)

func key(h, k: String) -> void:
	if k == "حذف": h._say_txt = h._say_txt.substr(0, maxi(0, h._say_txt.length() - 1))
	elif h._say_txt.length() < 90: h._say_txt += k
	h.open_app("chat")
