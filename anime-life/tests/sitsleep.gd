extends SceneTree
# sit anywhere (ground, lowered eye, stand by button), sleep anywhere (random wake band). env OUT prefix
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var p = m.get_node("Player"); p.teleport(Vector3(3, 0.1, 30))
	for i in 5: await process_frame
	var t = p.touch
	var eye0: float = p.cam.global_position.y
	t.sitbtn.pressed.emit()
	for i in 10: await process_frame
	var eye1: float = p.cam.global_position.y
	print("SS sit ", p.sitting, " eye ", snappedf(eye0, 0.01), " -> ", snappedf(eye1, 0.01), " label ", t.sitbtn.text)
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "sit.png")
	t.sitbtn.pressed.emit()
	for i in 5: await process_frame
	print("SS stand ", not p.sitting)
	var bands := {0: 0, 1: 0, 2: 0}
	for i in 60:
		var h: float = m.random_wake_hour()
		if h < 10: bands[0] += 1
		elif h < 15: bands[1] += 1
		else: bands[2] += 1
	print("SS bands ", bands)
	var dn = m.daynight; dn.hour = 15.0
	t.slpbtn.pressed.emit()
	for i in 20: await process_frame
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "sleep.png")
	await create_timer(3.4).timeout
	var h2: float = dn.hour
	print("SS slept hour ", snappedf(h2, 0.1))
	var ok: bool = eye1 < eye0 - 0.3 and bands[0] > 0 and bands[1] > 0 and bands[2] > 0 and (h2 < 10 or (h2 > 11 and h2 < 14.1) or h2 > 20)
	print("SS ", "PASS" if ok else "FAIL")
	quit()
