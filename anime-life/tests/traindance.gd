extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var ok := true
	var t = m.train
	# music: default track and cycling
	t.play_song(0)
	print("XX song0=", t.DANCE_SONGS[t.song], " on=", t.music_on, " stream=", t._music.stream != null)
	ok = ok and t.music_on and str(t.DANCE_SONGS[t.song]) == "techno_128" and t._music.stream != null
	var names := []
	for i in 4:
		names.append(str(t.DANCE_SONGS[t.song])); t.next_song()
	print("XX cycle=", names, " back to ", t.DANCE_SONGS[t.song])
	ok = ok and names.size() == 4 and str(t.DANCE_SONGS[t.song]) == "techno_128"
	ok = ok and t._music.stream != null and (t._music.stream as AudioStreamOggVorbis).loop == true
	t.stop_music()
	ok = ok and not t.music_on
	# dance car zone
	t.set_process(false); t.dir = -1.0; t.z = t.stop_z_for(-1.0); t._place()
	var spot: Vector3 = t.dance_spot()
	print("XX dance spot=", spot, " in=", t.in_dance_car(spot))
	ok = ok and t.in_dance_car(spot)
	ok = ok and not t.in_dance_car(spot + Vector3(0, 0, 20))
	# the button and the dance state
	m.player.teleport(spot)
	for i in 6: await physics_frame
	for i in 4: await process_frame
	print("XX button visible=", m.player.touch.dncbtn.visible)
	ok = ok and m.player.touch.dncbtn.visible
	m.player.touch.dncbtn.pressed.emit()
	print("XX after tap: dancing=", m.player.dancing, " music=", t.music_on, " song=", t.DANCE_SONGS[t.song])
	ok = ok and m.player.dancing != "" and t.music_on
	var s1: String = str(t.DANCE_SONGS[t.song])
	m.player.touch.dncbtn.pressed.emit()
	ok = ok and str(t.DANCE_SONGS[t.song]) != s1
	print("XX second tap song=", t.DANCE_SONGS[t.song])
	# walking out stops it
	m.player.teleport(spot + Vector3(0, 0, 25))
	for i in 6: await physics_frame
	for i in 4: await process_frame
	print("XX after leaving: dancing='", m.player.dancing, "' music=", t.music_on, " visible=", m.player.touch.dncbtn.visible)
	ok = ok and m.player.dancing == "" and not t.music_on
	# the avatar rig carries the dance clips
	var ch = load("res://actors/character.gd").new()
	root.add_child(ch)
	var built: bool = ch.setup()
	print("XX avatar clips: built=", built, " bounce=", ch.ap.has_animation("dance_bounce"), " sway=", ch.ap.has_animation("dance_sway"), " spin=", ch.ap.has_animation("dance_spin"))
	ok = ok and built and ch.ap.has_animation("dance_bounce") and ch.ap.has_animation("dance_sway") and ch.ap.has_animation("dance_spin")
	ch.dance("dance_spin")
	ok = ok and ch.dancing == "dance_spin"
	ch.stop_dance()
	ok = ok and ch.dancing == ""
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
