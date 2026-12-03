extends RefCounted
# Local multiplayer panel: host or join a friend over a Wi-Fi hotspot. The network node lives in the world (world/net_play.gd).
static func build(h, cw: float, ch: float) -> void:
	h._title("لعب محلي", cw)
	var u: float = h._u
	var net = h.get_tree().root.find_child("NetPlay", true, false)
	var live: bool = net != null and net.on
	var st = h._lbl(net.status() if net != null else "الخدمة غير جاهزة", 13, Color(1, 1, 1, 0.85))
	st.position = Vector2(10 * u, 40 * u); st.size = Vector2(cw - 20 * u, 44 * u); h.content.add_child(st)
	var info = h._lbl("نفس شبكة الواي فاي أو نقطة اتصال الجوال. المضيف يضغط استضافة، والثاني يكتب عنوانه ويضغط انضمام.", 11, Color(1, 1, 1, 0.6))
	info.position = Vector2(10 * u, 84 * u); info.size = Vector2(cw - 20 * u, 48 * u); h.content.add_child(info)
	var ip := LineEdit.new(); ip.placeholder_text = "عنوان المضيف، مثل 192.168.43.1"; ip.text = ""
	ip.position = Vector2(10 * u, 136 * u); ip.size = Vector2(cw - 20 * u, 36 * u)
	ip.add_theme_font_size_override("font_size", int(13 * u)); h.content.add_child(ip)
	var bh := 40.0 * u
	var host_b = h._btn("استضافة", 15, Color(0.20, 0.55, 0.32)); host_b.position = Vector2(10 * u, 184 * u); host_b.size = Vector2((cw - 26 * u) * 0.5, bh)
	host_b.pressed.connect(func(): net.host(); h.open_app("net")); h.content.add_child(host_b)
	var join_b = h._btn("انضمام", 15, Color(0.20, 0.42, 0.62)); join_b.position = Vector2(16 * u + (cw - 26 * u) * 0.5, 184 * u); join_b.size = Vector2((cw - 26 * u) * 0.5, bh)
	join_b.pressed.connect(func(): net.join(ip.text); h.open_app("net")); h.content.add_child(join_b)
	var out_b = h._btn("خروج", 14, Color(1, 1, 1, 0.14)); out_b.position = Vector2(10 * u, 232 * u); out_b.size = Vector2((cw - 26 * u) * 0.5, bh)
	out_b.pressed.connect(func(): net.leave(); h.open_app("net")); h.content.add_child(out_b)
	var rf = h._btn("تحديث", 14, Color(1, 1, 1, 0.14)); rf.position = Vector2(16 * u + (cw - 26 * u) * 0.5, 232 * u); rf.size = Vector2((cw - 26 * u) * 0.5, bh)
	rf.pressed.connect(func(): h.open_app("net")); h.content.add_child(rf)
	if live:
		var w = h._lbl("الأصدقاء المتصلون: %d" % (net.avatars.size()), 12, Color(1, 1, 1, 0.75))
		w.position = Vector2(10 * u, 280 * u); w.size = Vector2(cw - 20 * u, 24 * u); h.content.add_child(w)
