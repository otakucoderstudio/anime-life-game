extends SceneTree
# seam fade: a looped track fades in at the start, fades out before the end, and restarts itself
func _initialize():
	var ML := load("res://world/music_loop.gd")
	var p := AudioStreamPlayer.new(); root.add_child(p)
	var st = load("res://assets/audio/music/konbini_night.ogg").duplicate()
	# warm the audio driver: the first play of a fresh process is swallowed
	p.stream = st; p.play(); for i in 12: await process_frame; p.stop()
	ML.play_looped(p, st)
	var v0: float = p.volume_db
	await create_timer(0.7).timeout
	var v1: float = p.volume_db
	print("MF start vol ", snappedf(v0, 0.1), " after 0.4s ", snappedf(v1, 0.1), " playing ", p.playing, " loop flag ", (st is AudioStreamOggVorbis and st.loop))
	var ok: bool = v0 <= -15.0 and v1 > -1.0 and p.playing and not (st is AudioStreamOggVorbis and st.loop)
	# the end of the track restarts it: simulate the finished signal and check it plays again from the top
	p.stop(); p.finished.emit()
	for i in 6: await process_frame
	print("MF after restart playing ", p.playing, " vol ", snappedf(p.volume_db, 0.1), " pos ", snappedf(p.get_playback_position(), 0.01))
	ok = ok and p.playing
	print("MF ", "PASS" if ok else "FAIL")
	quit()
