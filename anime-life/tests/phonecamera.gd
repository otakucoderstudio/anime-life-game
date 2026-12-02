extends SceneTree
# phone Camera app: shutter saves a photo inside user://photos. env OUT
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open(); h.open_app("camera")
	for i in 3: await process_frame
	var n0: int = h.photo_files().size()
	var f = await h.take_photo()
	for i in 4: await process_frame
	var n1: int = h.photo_files().size()
	print("PC photos ", n0, " -> ", n1, " ", f)
	if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	print("PC ", "PASS" if n1 == n0 + 1 and h.visible else "FAIL")
	quit()
