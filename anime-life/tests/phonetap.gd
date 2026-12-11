extends SceneTree
# Real tap path: press the phone button (a real mouse click at its centre), check the host opens, click the map nav button, then "open map", check the real map is full.
func _click(p: Vector2) -> void:
	for pr in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pr; var f: Vector2 = Vector2(root.size) / root.get_visible_rect().size; e.position = p * f; e.global_position = p * f
		Input.parse_input_event(e); await process_frame; await process_frame
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var tc = m.player.touch; var h = m.get_node("PhoneHost")
	print("PB ", tc.pbtn.get_global_rect(), " vis=", tc.pbtn.is_visible_in_tree(), " ph=", tc.phone_host, " vp=", root.get_visible_rect().size, " win=", root.size)
	await _click(tc.pbtn.get_global_rect().get_center())
	print("TAP1 host_open=", h.is_open(), " touch_visible=", tc.visible)
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/tap_1_host.png")
	await _click(h._btns["app_map"].get_global_rect().get_center())
	for i in 4: await process_frame
	print("TAP2 screen=", h._screen, " open_map_btn=", h.map_btn.visible)
	root.get_viewport().get_texture().get_image().save_png("/downloads/tap_2_map_shell.png")
	await _click(h.map_btn.get_global_rect().get_center())
	for i in 4: await process_frame
	print("TAP3 host_open=", h.is_open(), " map_full=", m.mapfly.full)
	root.get_viewport().get_texture().get_image().save_png("/downloads/tap_3_real_map.png")
	quit()
