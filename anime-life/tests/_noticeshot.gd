# THE KEEPER NOTICES THE PHONE, photographed from where the player stands. Enter the cafe through the door, stand two metres
# from the keeper with the fold in the pocket, and let him speak.
extends SceneTree

func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ms = m.mission
	var ph = m.mapfly.phone
	var kind := OS.get_environment("AL_KIND")
	if kind == "": kind = "cafe"
	ph.own_id = "phone_06"        # the flagship fold, 298,000
	var ret := Vector3(9.6, 0.1, -4.0)
	for d in m.doors:
		if String(d.get("kind", "")) == kind and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade(kind, ret)
	for i: int in 20: await process_frame
	var kp: Dictionary = ms.keepers[kind]
	var kn: Node3D = kp["node"]
	var at: Vector3 = kn.global_position
	# Stand between the keeper and the room's own spawn point: that line is inside the room by construction, so the camera
	# cannot end up through a wall the way it did when the offset was a fixed -2.2 in z.
	var dir: Vector3 = m.player.global_position - at
	dir.y = 0.0; dir = dir.normalized()
	m.player.teleport(at + dir * 2.2)
	m.player.yaw = atan2(dir.x, dir.z)
	print("NOTICESHOT keeper_at=%s player_at=%s" % [str(at), str(m.player.global_position)])
	for i: int in 6: await process_frame
	kp["armed"] = false                   # so the walk-up does not fire a second time over the top of this line
	ms.state = "idle"; ms.deadline = 0.0; ms.noticed = {}   # the walk-up on arrival already spent the notice; reset so the frame shows it
	if kind == "cafe": ms._at_start()
	else: ms._at_shop()
	print("NOTICESHOT with notice: '%s'" % String(kp["bubble"].text).replace("\n", " | "))
	await _shot("/tmp/notice_%s.png" % kind + "")
	# THE SAME KEEPER, THE SAME LINE, WITHOUT THE NOTICE: same run, same camera, so the two frames can be compared.
	ms.state = "idle"; ms.deadline = 0.0; ms.noticed = {kind: 3}
	kp["armed"] = false
	if kind == "cafe": ms._at_start()
	else: ms._at_shop()
	print("NOTICESHOT without notice: '%s'" % String(kp["bubble"].text).replace("\n", " | "))
	await _shot("/tmp/notice_%s_nonotice.png" % kind + "")
	quit(0)
