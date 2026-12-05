extends SceneTree
# phone Music app: the progress bar advances while playing, the time label tracks it, a tap seeks. env OUT
func _initialize():
	DirAccess.remove_absolute("user://music.cfg")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open(); h.music_choose("/tmp/music"); h.open_app("music")
	for i in 4: await process_frame
	h.music_play()
	for i in 3: await process_frame
	var w0: float = h.mus._bar_fill.size.x
	var t0: String = h.mus._bar_lbl.text
	for i in 40: await process_frame
	await create_timer(1.2).timeout
	var w1: float = h.mus._bar_fill.size.x
	var t1: String = h.mus._bar_lbl.text
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	# tap near the middle of the bar: the position jumps and the label follows
	h.mus.seek_frac(0.5)
	for i in 4: await process_frame
	var w2: float = h.mus._bar_fill.size.x
	var t2: String = h.mus._bar_lbl.text
	var total: float = h.mus._length()
	var pos: float = h.mus._mus.get_playback_position()
	print("MB bar ", w0, " -> ", w1, " tap ", w2, " w=", h.mus._bar_w, " lbl ", t0, " | ", t1, " | ", t2, " total ", total, " pos ", pos)
	var advanced: bool = w1 > w0 + 0.5
	var half: bool = absf(w2 - h.mus._bar_w * 0.5) < h.mus._bar_w * 0.05   # it keeps playing, so allow a few frames of drift
	var label_ok: bool = t1.find("/") > 0 and t1 != t0
	var seeked: bool = total > 0.0 and absf(pos - total * 0.5) < 2.0
	print("MB advanced ", advanced, " half ", half, " label ", label_ok, " seeked ", seeked)
	print("MB ", "PASS" if advanced and half and label_ok and seeked else "FAIL")
	quit()
