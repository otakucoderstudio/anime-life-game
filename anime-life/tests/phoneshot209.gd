extends SceneTree
# 20:9 phone check: the phone High canvas is 16:9, the X6c in landscape is 20:9. Nothing may be cropped or letterboxed.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var h = m.get_node("PhoneHost"); h.open()
	for i in 8: await process_frame
	print("P209 window=", DisplayServer.window_get_size(), " canvas=", root.content_scale_size, " visible=", root.get_viewport().get_visible_rect().size)
	root.get_viewport().get_texture().get_image().save_png("/downloads/phone_209.png")
	quit()
