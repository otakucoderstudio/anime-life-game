extends SceneTree
# phone held in 3D: the camera zooms, the screen texture is the phone UI, a tap at the screen centre reaches the SubViewport UI. env OUT
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open()
	for i in 40: await process_frame
	print("PH fov ", root.get_viewport().get_camera_3d().fov, " held ", h.held != null and h.held.is_inside_tree())
	var uv: Vector2 = h.screen_uv(Vector2(715, 300))
	print("PH uv ", uv)
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	var bt: Button = null
	for b in h.content.find_children("*", "Button", true, false):
		bt = b; break
	var c: Vector2 = (bt.get_global_rect().get_center() - Vector2.ZERO) / Vector2(h.sub.size)
	var cam = root.get_viewport().get_camera_3d()
	var tp: Vector2 = cam.unproject_position(h._quad.global_transform * Vector3((c.x - 0.5) * h.SCR_M.x, (0.5 - c.y) * h.SCR_M.y, 0))
	print("PH tile ", bt.name, " ", tp)
	for dn in [true, false]:
		var ev := InputEventMouseButton.new(); ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = dn; ev.position = tp; ev.button_mask = 1 if dn else 0
		h._input(ev); await process_frame; await process_frame
	print("PH tap app=", h._app)
	print("PH ", "PASS" if h._app != "home" and root.get_viewport().get_camera_3d().fov < 40.0 else "FAIL")
	h.close()
	for i in 3: await process_frame
	print("PH after close fov ", root.get_viewport().get_camera_3d().fov)
	quit()
