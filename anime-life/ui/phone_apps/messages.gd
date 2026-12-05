extends RefCounted
# Messages (private threads) and Chat (group) for the phone: quick replies, the contact answers, everything saved in
# user://chat_<app>.json. Split out of ui/phone_host.gd; the host owns THREADS, _th_view and the app routing.

func _file(a: String) -> String: return "user://chat_%s.json" % a
func load_threads(a: String) -> Dictionary:
	if FileAccess.file_exists(_file(a)):
		var d = JSON.parse_string(FileAccess.get_file_as_string(_file(a)))
		if d is Dictionary: return d
	return {}
func save_threads(a: String, d: Dictionary) -> void:
	var f := FileAccess.open(_file(a), FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(d))
func msgs(a: String, t: Array, d: Dictionary) -> Array:
	if d.has(t[0]): return d[t[0]]
	return [["them", String(t[2][0])]]
func reply(h, a: String, tid: String, opt: int) -> void:
	for t in h.THREADS[a]:
		if t[0] != tid: continue
		var d := load_threads(a); var m: Array = msgs(a, t, d)
		m.append(["me", String(t[2][1 + opt])]); m.append(["them", String(t[3][opt % t[3].size()])])
		d[tid] = m; save_threads(a, d)
	h.open_app(a)
func build(h, a: String, cw: float, ch: float) -> void:
	if not h._th_view.begins_with("chat:"): h._title("الرسائل" if a == "messages" else "الدردشة", cw)   # the session views draw their own title
	var d := load_threads(a)
	var y = 52.0 * h._u
	if h._th_view != "" and not h._th_view.begins_with(a + ":"): h._th_view = ""
	if h._th_view == "":
		# players in the session: a quick chat with phrases and emoji, the emoji showing over the sender's head
		var npr = h.get_tree().root.find_child("NetPlay", true, false)
		if a == "chat" and npr != null and npr.on:
			var last: String = "قل سلام أو إيموجي"
			if npr.chat_log.size() > 0:
				var e: Dictionary = npr.chat_log[npr.chat_log.size() - 1]
				last = "%s: %s" % [npr.player_name(int(e["who"])), String(e["text"])]
			var sb = h._btn("لاعبون في الجلسة (%d)\n%s" % [npr.avatars.size(), last], 13, Color(0.20, 0.42, 0.62)); sb.position = Vector2(10 * h._u, y); sb.size = Vector2(cw - 20 * h._u, 62 * h._u)
			sb.pressed.connect(func(): h._th_view = "chat:net"; h.open_app("chat")); h.content.add_child(sb); y += 70 * h._u
		for t in h.THREADS[a]:
			var m: Array = msgs(a, t, d)
			var b = h._btn(String(t[1]) + "\n" + String(m[m.size() - 1][1]), 13, Color(1, 1, 1, 0.1)); b.position = Vector2(10 * h._u, y); b.size = Vector2(cw - 20 * h._u, 62 * h._u)
			var tid: String = t[0]
			b.pressed.connect(func(): h._th_view = a + ":" + tid; h.open_app(a)); h.content.add_child(b); y += 70 * h._u
		return
	var tid2 = h._th_view.get_slice(":", 1)
	if tid2 == "net": h._net_chat(cw, ch); return
	if tid2 == "type": h._net_type(cw, ch); return
	for t in h.THREADS[a]:
		if t[0] != tid2: continue
		var back = h._btn("<", 16, Color(1, 1, 1, 0.12), Color.WHITE, false); back.position = Vector2(8 * h._u, 8 * h._u); back.size = Vector2(36 * h._u, 30 * h._u)
		back.pressed.connect(func(): h._th_view = ""; h.open_app(a)); h.content.add_child(back)
		var nl = h._lbl(String(t[1]), 15, Color.WHITE); nl.position = Vector2(48 * h._u, 8 * h._u); nl.size = Vector2(cw - 96 * h._u, 30 * h._u); h.content.add_child(nl)
		var m: Array = msgs(a, t, d)
		var shown: Array = m.slice(maxi(0, m.size() - 6))
		var yy = 52.0 * h._u
		for e in shown:
			var me: bool = e[0] == "me"
			var bl = h._lbl(String(e[1]), 12, Color.WHITE if me else Color(1, 1, 1, 0.92)); bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var bw := cw * 0.72
			var pn = Panel.new(); pn.add_theme_stylebox_override("panel", h._sb(h._accent.darkened(0.2) if me else Color(1, 1, 1, 0.14), 12 * h._u))
			pn.size = Vector2(bw, 42 * h._u); pn.position = Vector2(cw - bw - 8 * h._u if me else 8 * h._u, yy); h.content.add_child(pn)
			bl.position = pn.position + Vector2(6 * h._u, 2 * h._u); bl.size = Vector2(bw - 12 * h._u, 38 * h._u); h.content.add_child(bl); yy += 48 * h._u
		var ry = ch - 3 * 40 * h._u - 6 * h._u
		for i in 3:
			var q = h._btn(String(t[2][1 + i]), 12, h._accent.darkened(0.1)); q.position = Vector2(10 * h._u, ry + i * 40 * h._u); q.size = Vector2(cw - 20 * h._u, 34 * h._u)
			var oi := i; var tt: String = t[0]
			q.pressed.connect(func(): h.reply_thread(a, tt, oi)); h.content.add_child(q)
