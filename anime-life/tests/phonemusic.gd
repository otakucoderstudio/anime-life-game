extends SceneTree
# phone Music app: folder browser, choose a folder, list mp3/ogg, play, next, previous. env OUT
func _initialize():
	DirAccess.remove_absolute("user://music.cfg")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open(); h.mus._mus_browse = "/tmp/music"; h.open_app("music")
	for i in 3: await process_frame
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "_browse.png")
	h.music_choose("/tmp/music")
	for i in 3: await process_frame
	var n: int = h.music_tracks().size()
	h.music_play()
	for i in 10: await process_frame
	var playing0: bool = h.mus._mus != null and h.mus._mus.playing
	var name0: String = h.mus._mus_files[h.mus._mus_i]
	h.music_step(1, false)
	for i in 10: await process_frame
	var name1: String = h.mus._mus_files[h.mus._mus_i]
	var playing1: bool = h.mus._mus.playing
	h.music_step(-1, false)
	var back: String = h.mus._mus_files[h.mus._mus_i]
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "_player.png")
	print("PM tracks ", n, " ", name0, " ", name1, " play ", playing0, playing1, " back ", back)
	print("PM ", "PASS" if n == 2 and playing0 and playing1 and name0 != name1 and back == name0 else "FAIL")
	quit()
