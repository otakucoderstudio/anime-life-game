extends SceneTree
# Touch art check: textures load, the pressed art shows only while the finger is really down, joystick active art during a drag, layout does not overlap.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var p = m.player; var t = p.touch; var fails := 0
	var tag := OS.get_environment("SHOT")
	var d0: Dictionary = m.doors[0]; p.teleport(Vector3(d0.p[0], 0.1, d0.p[2])); for i in 40: await physics_frame   # next to the cafe door so the interact prompt shows
	var s := root.get_visible_rect().size
	var oshown: bool = t.obtn.visible
	var ok1: bool = t.base.texture.resource_path.ends_with("joystick_base_normal.png") and t.knob.texture.resource_path.ends_with("joystick_knob_normal.png")
	var rects: Array = [t.btn.get_global_rect(), t.qbtn.get_global_rect(), t.obtn.get_global_rect(), t.base.get_global_rect()]
	var overlap := false
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]): overlap = true
	var inside := true
	for r in rects: if not Rect2(Vector2.ZERO, s).encloses(r): inside = false
	print("TOUCHUI rects btn ", rects[0], " q ", rects[1], " o ", rects[2], " base ", rects[3])
	print("TOUCHUI normal_art=", ok1, " obtn_visible=", t.obtn.visible, " overlap=", overlap, " inside_screen=", inside, " viewport=", s)
	if tag != "":
		await process_frame; await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/touch_%s_normal.png" % tag)
	# real press on Jump: pressed style while down, normal after release
	var cv: Vector2 = t.btn.get_global_rect().get_center()
	var c: Vector2 = cv * Vector2(DisplayServer.window_get_size()) / s   # injected events use window pixels; the viewport stretch maps them back
	var ev := InputEventMouseButton.new(); ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true; ev.position = c; ev.global_position = c
	var mv := InputEventMouseMotion.new(); mv.position = c; mv.global_position = c; Input.parse_input_event(mv); await process_frame; await process_frame
	Input.parse_input_event(ev); for i in 4: await process_frame
	var down: bool = t.btn.get_draw_mode() == BaseButton.DRAW_PRESSED
	print("TOUCHUI dbg draw_mode=", t.btn.get_draw_mode(), " hovered=", t.btn.is_hovered(), " c=", c, " sz=", t.btn.size)
	var hover_only: bool = true
	if tag != "":
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/touch_%s_jumpdown.png" % tag)
	var up := InputEventMouseButton.new(); up.button_index = MOUSE_BUTTON_LEFT; up.pressed = false; up.position = c; up.global_position = c
	Input.parse_input_event(up); for i in 4: await process_frame
	var released: bool = t.btn.get_draw_mode() != BaseButton.DRAW_PRESSED
	print("TOUCHUI jump pressed_while_down=", down, " normal_after_release=", released)
	# joystick drag: active art, then back to normal
	var o: Vector2 = t._origin()
	var d := InputEventScreenTouch.new(); d.index = 0; d.pressed = true; d.position = o + Vector2(50, 0); Input.parse_input_event(d)
	for i in 4: await process_frame
	var act: bool = t.base.texture.resource_path.ends_with("joystick_base_active.png") and t.knob.texture.resource_path.ends_with("joystick_knob_pressed.png") and t.move.length() > 0.3
	if tag != "":
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/touch_%s_stick.png" % tag)
	var u := InputEventScreenTouch.new(); u.index = 0; u.pressed = false; u.position = o; Input.parse_input_event(u)
	for i in 4: await process_frame
	var back: bool = t.base.texture.resource_path.ends_with("joystick_base_normal.png") and t.move.length() < 0.01
	print("TOUCHUI stick active_while_dragging=", act, " normal_after=", back)
	if not (ok1 and not overlap and inside and down and released and act and back and oshown): fails += 1
	print("TOUCHUI DONE fails=", fails)
	quit()
