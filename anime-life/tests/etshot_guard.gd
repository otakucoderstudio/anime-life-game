extends SceneTree
# FRAMES: the west guard on the level-1 balcony strip, from outside the building and from inside the balcony.
func _initialize():
	var pre: String = OS.get_environment("OUT"); if pre == "": pre = "/downloads/guard"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 40: await physics_frame
	var org: Vector3 = m.interior.global_position
	var bb: AABB = m.interior._bb
	var sbb: AABB = m.interior._bounds(m.interior.outer_shell, m.interior.outer_shell)
	print("TAG strip x %.4f..%.4f z %.4f..%.4f shellfront %.4f" % [bb.position.x, bb.end.x, bb.position.z, bb.end.z, sbb.position.z])
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 62.0; cam.current = true
	var zc: float = (bb.position.z + sbb.position.z) * 0.5
	# A: outside the building to the west, wide enough to read the parapet, the floor behind it and the drop below
	var shots := [
		["_out_wide", Vector3(-7.20, 6.10, zc + 2.60), Vector3(-2.80, 3.80, zc - 0.20)],
		["_out_mid", Vector3(-4.90, 5.10, zc + 1.30), Vector3(-2.80, 3.70, zc - 0.40)],
		["_in_wide", Vector3(-1.15, 4.95, zc - 1.30), Vector3(-2.86, 3.55, zc + 0.70)],
	]
	for sh in shots:
		cam.global_position = org + (sh[1] as Vector3)
		cam.look_at(org + (sh[2] as Vector3), Vector3.UP)
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(pre + String(sh[0]) + ".png")
		print("TAG shot %s cam %s look %s" % [sh[0], sh[1], sh[2]])
	quit()
