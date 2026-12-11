extends SceneTree
# footsteps: the nine oggs decode, the surface follows what is under the feet, and a friend's step plays at their avatar
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var fs = root.find_child("Footsteps", true, false)
	var net = root.find_child("NetPlay", true, false)
	var n := 0
	for surf in ["asphalt", "grass", "wood"]:
		n += (fs._snd[surf] as Array).size()
		var st: AudioStream = fs._snd[surf][0]
		print("FST ", surf, " takes ", (fs._snd[surf] as Array).size(), " len ", snappedf(st.get_length(), 0.01))
	print("FST total oggs ", n)
	var road: String = fs.surface_at(Vector3(0, 0.02, -20))
	var walk: String = fs.surface_at(Vector3(8, 0.36, -20))
	var grass: String = fs.surface_at(Vector3(40, 0.02, 40))
	print("FST surfaces road=", road, " sidewalk=", walk, " grass=", grass)
	fs.player.indoor = true
	var wood: String = fs.surface_at(Vector3(0, 0.02, -20))
	fs.player.indoor = false
	print("FST indoor=", wood)
	fs._play_local("grass")
	print("FST local playing ", fs._local.playing, " stream ", fs._local.stream != null)
	net.on = true; net.role = "host"; net._spawn(2)
	fs._on_step(2, "wood")
	var av = net.avatars[2]
	var p3 = av.get_node_or_null("Step_2")
	print("FST remote player ", p3 != null and p3.playing, " max_dist ", p3.max_distance if p3 != null else 0)
	var ok: bool = n == 9 and road == "asphalt" and walk == "asphalt" and grass == "grass" and wood == "wood" and fs._local.playing and p3 != null and p3.playing
	print("FST ", "PASS" if ok else "FAIL")
	quit()
