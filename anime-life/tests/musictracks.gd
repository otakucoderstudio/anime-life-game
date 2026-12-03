extends SceneTree
# Hotaru's three bundled tracks: they decode in Godot, report a sane length, play, and accept a loop flag
func _initialize():
	var dir := "res://assets/audio/music/"
	var names := ["rooftop_dusk", "konbini_night", "paper_lanterns"]
	# the first play() of a fresh process is swallowed while the audio driver starts: warm it up first
	var warm := AudioStreamPlayer.new(); root.add_child(warm)
	warm.stream = load(dir + "rooftop_dusk.ogg"); warm.play()
	for i in 20: await process_frame
	warm.stop(); warm.queue_free(); await process_frame
	var ok := true
	for n in names:
		var p: String = dir + n + ".ogg"
		if not ResourceLoader.exists(p):
			print("MT MISSING ", p); ok = false; continue
		var st = load(p)
		var len_s: float = st.get_length() if st != null else -1.0
		var sr: int = int(st.get("mix_rate")) if st != null and st.get("mix_rate") != null else -1
		var ch: int = int(st.get("channels")) if st != null and st.get("channels") != null else -1
		var dup = st.duplicate() if st != null else null
		if dup != null and dup is AudioStreamOggVorbis: dup.loop = true
		var pl := AudioStreamPlayer.new(); root.add_child(pl)
		pl.stream = dup; pl.play()
		for i in 30: await process_frame
		var pos: float = pl.get_playback_position()
		var playing: bool = pl.playing
		pl.stop(); pl.queue_free()
		print("MT ", n, " len ", snappedf(len_s, 0.01), "s sr ", sr, " ch ", ch, " loop ", (dup != null and dup is AudioStreamOggVorbis and dup.loop), " played ", snappedf(pos, 0.001), "s playing ", playing)
		ok = ok and len_s > 10.0 and (playing or pos > 0.0)
	print("MT ", "PASS" if ok else "FAIL")
	quit()
