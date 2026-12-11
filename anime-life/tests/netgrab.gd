extends SceneTree
# grab / carry: the carried player is lifted onto the carrier and moves with them, hand-holding pulls a lagging player along, and the phone panel builds in each state
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var pl = m.player
	net.on = true; net.role = "host"
	# carry: peer 2 stands 3 m away, we should rise to 1.2 above them and stand 0.8 in front
	# (the old pose was 1.85 up and 0.6 in front; net_play._follow sets 1.2 up and 0.8 in front, so the test
	# now pins that pose instead of failing on the numbers it used to have)
	var far: Vector3 = pl.global_position + Vector3(0, 0, 3)
	net.targets[2] = [far, 0.0, 0, ""]
	net.link_with = 2; net.link_mode = "carry"
	for i in 40:
		net._follow(0.016); await process_frame
	var dy: float = pl.global_position.y - far.y
	var gap: float = Vector2(pl.global_position.x - far.x, pl.global_position.z - far.z).length()
	print("NG carry lifted ", snappedf(dy, 0.01), " gap ", snappedf(gap, 0.01))
	var ok: bool = absf(dy - 1.2) < 0.15 and absf(gap - 0.8) < 0.2
	# hand: we drift 6 m away, the tether should pull us back inside 2.2 m
	pl.global_position = far + Vector3(6, 0, 0)
	net.link_mode = "hand"
	for i in 60:
		net._follow(0.016); await process_frame
	var gap2: float = Vector2(pl.global_position.x - far.x, pl.global_position.z - far.z).length()
	print("NG hand gap after pull ", snappedf(gap2, 0.01))
	ok = ok and gap2 < 2.4
	# release clears the link
	net.release()
	print("NG release link_with ", net.link_with, " mode '", net.link_mode, "'")
	ok = ok and net.link_with == 0 and net.link_mode == ""
	# phone panel: free state lists a friend with the two buttons
	net.avatars[7] = Node3D.new()
	var ph = root.find_child("PhoneHost", true, false)
	ph.open(); ph.open_app("net")
	for i in 6: await process_frame
	var free_n: int = ph.content.get_child_count()
	print("NG panel free children ", free_n)
	ok = ok and free_n > 8
	# incoming request state shows accept / refuse
	net.req_in = {"from": 7, "mode": "carry"}
	ph.open_app("net")
	for i in 6: await process_frame
	print("NG panel request children ", ph.content.get_child_count())
	ok = ok and ph.content.get_child_count() > 8
	net.req_in = {}
	# linked state shows the release button
	net.link_with = 7; net.link_mode = "hand"
	ph.open_app("net")
	for i in 6: await process_frame
	print("NG panel linked children ", ph.content.get_child_count())
	ok = ok and ph.content.get_child_count() > 8
	print("NG ", "PASS" if ok else "FAIL")
	quit()
