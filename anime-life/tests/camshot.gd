extends SceneTree
# camera + gallery renders after the phone_host split. env OUT prefix
func _initialize():
	var pre: String = OS.get_environment("OUT"); if pre == "": pre = "/downloads/cam"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open()
	for i in 10: await process_frame
	h.open_app("camera"); for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png(pre + "_camera.png")
	var fs: Array = h.photo_files()
	if fs.size() > 0:
		h._gal_view = fs[fs.size() - 1]; h.open_app("gallery"); for i in 20: await process_frame
		root.get_viewport().get_texture().get_image().save_png(pre + "_gallery.png")
		h._gal_view = ""; h.open_app("gallery"); for i in 20: await process_frame
		root.get_viewport().get_texture().get_image().save_png(pre + "_grid.png")
	quit()
