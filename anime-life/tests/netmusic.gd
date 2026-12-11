extends SceneTree
# shared music: a bundled track plays positionally on the other phones, fades with distance, stops on request. env OUT render
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var ph = root.find_child("PhoneHost", true, false)
	net.on = true; net.role = "host"
	net._spawn(2)
	net.avatars[2].global_position = m.player.global_position + Vector3(6, 0, -6)
	# peer 2 starts a bundled track: it must play on a positional player riding on their avatar
	net._apply_music(2, "konbini_night", true, 0.0)
	for i in 20: await process_frame
	var pl: AudioStreamPlayer3D = net._mplayers.get(2, null)
	var on_avatar: bool = pl != null and pl.get_parent() == net.avatars[2]
	var st = pl.stream if pl != null else null
	print("NM track ", (st != null), " loop ", (st is AudioStreamOggVorbis and st.loop), " on avatar ", on_avatar, " unit ", (pl.unit_size if pl != null else -1.0), " maxd ", (pl.max_distance if pl != null else -1.0), " playing ", (pl.playing if pl != null else false))
	var ok: bool = pl != null and on_avatar and st != null and pl.max_distance >= 25.0 and pl.unit_size > 0.0
	# stopping removes it
	net._apply_music(2, "", false, 0.0)
	for i in 4: await process_frame
	var gone: bool = net._mplayers.get(2, null) == null
	print("NM stopped ", gone)
	ok = ok and gone
	# the phone app: picking a bundled track starts it locally and tells the session
	ph.open(); ph.open_app("music")
	for i in 6: await process_frame
	ph.mus.play_shared("rooftop_dusk")
	for i in 8: await process_frame
	var mine: bool = ph.mus._shared == "rooftop_dusk" and ph.mus._mus != null and ph.mus._mus.playing
	print("NM phone shared ", ph.mus._shared, " playing ", (ph.mus._mus.playing if ph.mus._mus != null else false), " sent ", net.music.has(1))
	ok = ok and mine
	if OS.get_environment("OUT") != "":
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	ph.mus.stop_shared()
	for i in 4: await process_frame
	print("NM after stop shared '", ph.mus._shared, "'")
	ok = ok and ph.mus._shared == ""
	print("NM ", "PASS" if ok else "FAIL")
	quit()
