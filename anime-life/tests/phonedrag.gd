extends SceneTree
# phone drag: dragging the status bar moves the held phone, touches away from the phone still reach the joystick. env OUT, OUT2
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open()
	for i in 40: await process_frame
	var cam = root.get_viewport().get_camera_3d()
	var p0: Vector3 = h.held.position
	var top: Vector2 = cam.unproject_position(h._quad.global_transform * Vector3(0, SCR_Y(h) * 0.5 - 0.004, 0))
	print("PD kind top ", h._kind_at(top), " centre ", h._kind_at(cam.unproject_position(h._quad.global_transform.origin)))
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	var t := InputEventScreenTouch.new(); t.index = 3; t.pressed = true; t.position = top; h._input(t)
	for k in 6:
		var d := InputEventScreenDrag.new(); d.index = 3; d.position = top - Vector2(60, 0) * (k + 1) * 0.5 + Vector2(0, 20 * (k + 1)); d.relative = Vector2(-30, 20); h._input(d)
	t = InputEventScreenTouch.new(); t.index = 3; t.pressed = false; t.position = top; h._input(t)
	await process_frame
	var p1: Vector3 = h.held.position
	print("PD moved ", p0, " -> ", p1)
	if OS.get_environment("OUT2") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT2"))
	var far := Vector2(60, 600)
	print("PD far kind '", h._kind_at(far), "' touch visible ", h.touch.visible)
	var ok: bool = p1.x < p0.x - 0.005 and p1.y < p0.y and h._kind_at(far) == "" and h.touch.visible
	print("PD ", "PASS" if ok else "FAIL")
	quit()
func SCR_Y(h) -> float: return h.SCR_M.y
