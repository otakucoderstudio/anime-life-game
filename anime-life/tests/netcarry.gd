extends SceneTree
# carry: the carried body sits in front of the carrier and the carrier places it itself. env OUT render
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var pl = m.player
	net.on = true; net.role = "host"
	# 1) we are carried by peer 2, who stands 3 m ahead facing us
	var carrier: Vector3 = pl.global_position + Vector3(0, 0, 3)
	net.targets[2] = [carrier, 0.0, 0, ""]
	net.link_with = 2; net.link_mode = "carry"
	for i in 40:
		net._follow(0.016); await process_frame
	var up: float = pl.global_position.y - carrier.y
	var fz: float = pl.global_position.z - carrier.z   # yaw 0 faces -z, so carried should be ~0.8 m at -z
	print("NC carried up ", snappedf(up, 0.01), " forward_z ", snappedf(fz, 0.01))
	var ok: bool = absf(up - 1.2) < 0.15 and absf(fz + 0.8) < 0.2
	# 2) we are the carrier: peer 2's body must be placed in front of us, not where they say they are
	pl.yaw = 0.0
	net._spawn(2)
	var a: Node3D = net.avatars[2]
	a.global_position = pl.global_position + Vector3(0, 0, 12)
	for i in 40:
		net._place_avatars(); await process_frame
	var av: Vector3 = a.global_position
	var av_fz: float = av.z - pl.global_position.z; var av_up: float = av.y - pl.global_position.y
	print("NC carried avatar forward_z ", snappedf(av_fz, 0.01), " up ", snappedf(av_up, 0.01), " facing ", snappedf(a.rotation.y, 0.01))
	ok = ok and absf(av_fz + 0.8) < 0.25 and absf(av_up - 1.2) < 0.25 and pl.fly
	if OS.get_environment("OUT") != "":
		# spectator camera behind and above, so the carried body in front of the carrier is actually in frame
		var cam := Camera3D.new(); m.add_child(cam)
		cam.global_position = pl.global_position + Vector3(2.6, 2.4, 3.4)
		cam.look_at(pl.global_position + Vector3(0, 1.0, -0.8))
		cam.current = true
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
		cam.queue_free(); pl.cam.current = true
	# release clears it and the avatar goes back to its own reported position
	net.release(); net.avatars.erase(2)
	print("NC fly after release ", pl.fly, " carry_fly ", net._carry_fly)
	ok = ok and not pl.fly and not net._carry_fly
	print("NC ", "PASS" if ok else "FAIL")
	quit()
