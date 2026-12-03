extends SceneTree
# mini-game: a race to the fountain. Countdown, then the first player there wins and everyone is told.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var ph = root.find_child("PhoneHost", true, false)
	var mf = root.find_child("MapFly", true, false)
	net.on = true; net.role = "host"; net._spawn(2); net._me(2, "يوكي", Color(0.36, 0.75, 0.45))
	var tgt: Vector3 = net.race_target()
	print("RAC target ", tgt)
	net.race_start()
	for i in 4: await process_frame
	print("RAC countdown '", net.race_state(), "'")
	# during the countdown standing on the fountain does not win
	net.player.global_position = tgt
	for i in 3: await process_frame
	print("RAC winner during count ", int(net.race.get("winner", 0)))
	# after the countdown, being at the fountain wins
	net.race["t0"] = Time.get_ticks_msec() / 1000.0 - 5.0
	net.player.global_position = tgt
	for i in 6: await process_frame
	print("RAC winner ", int(net.race.get("winner", 0)), " state '", net.race_state(), "'")
	# the phone map shows the race button and the ring on the target
	ph.open(); ph.open_app("map")
	for i in 10: await process_frame
	var btn := false
	for c in ph.content.get_children():
		if c is Button and String(c.text) == "سباق": btn = true
	print("RAC map button ", btn)
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	var won: bool = int(net.race.get("winner", 0)) == multiplayer_win_id(net)
	print("RAC ", "PASS" if btn and won and net.race_state().begins_with("فاز") else "FAIL")
	quit()

func multiplayer_win_id(net) -> int:
	return net.multiplayer.get_unique_id()
