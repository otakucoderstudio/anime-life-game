# NAME THE LINE BY TAKING THINGS AWAY. Same camera as the frame, the mean colour of the line's patch read with everything
# present, with the shell hidden, and with the interior mesh hidden. A patch proves what covers that patch, so the patch
# sits on the line itself: x 496..508, y 300..500.
extends SceneTree
func _patch_mean(img: Image) -> Array:
	var s := [0.0, 0.0, 0.0]; var n := 0
	for x in range(496, 509):
		for y in range(300, 501, 4):
			var c := img.get_pixel(x, y)
			s[0] += c.r; s[1] += c.g; s[2] += c.b; n += 1
	return [s[0] / n, s[1] / n, s[2] / n]
func _side_mean(img: Image, x0: int, x1: int) -> Array:
	var s := [0.0, 0.0, 0.0]; var n := 0
	for x in range(x0, x1):
		for y in range(300, 501, 4):
			var c := img.get_pixel(x, y)
			s[0] += c.r; s[1] += c.g; s[2] += c.b; n += 1
	return [s[0] / n, s[1] / n, s[2] / n]
func _grab() -> Image:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_viewport().get_texture().get_image()
func _show(m) -> String:
	var img: Image = await _grab()
	var p: Array = _patch_mean(img)
	var l: Array = _side_mean(img, 470, 490)
	var r: Array = _side_mean(img, 515, 535)
	return "patch %.3f/%.3f/%.3f  left %.3f/%.3f/%.3f  right %.3f/%.3f/%.3f" % [p[0], p[1], p[2], l[0], l[1], l[2], r[0], r[1], r[2]]
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	var p = m.player
	var org: Vector3 = m.interior.global_position if m.interior != null else Vector3.ZERO
	p.teleport(org + Vector3(-2.45, 3.40, 1.70)); p.yaw = atan2(-1.0, 0.0)
	for i: int in 12: await process_frame
	print("H1LINE2 all        " + await _show(m))
	var shell: Node = null; var inter: Node = null
	for n in m.interior.get_children():
		if String(n.name).begins_with("et_house_1_sand_shed"): shell = n
		elif String(n.name).begins_with("et_house_1_int"): inter = n
	if shell != null:
		shell.visible = false
		print("H1LINE2 shell off  " + await _show(m))
		shell.visible = true
	if inter != null:
		inter.visible = false
		print("H1LINE2 interior off " + await _show(m))
		inter.visible = true
	print("H1LINE2 shell node %s interior node %s" % [str(shell.name) if shell else "none", str(inter.name) if inter else "none"])
	quit(0)
