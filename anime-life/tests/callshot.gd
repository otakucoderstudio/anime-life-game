extends SceneTree
# calls app render after the phone_host split. env OUT
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var h = m.get_node("PhoneHost"); h.open()
	for i in 10: await process_frame
	h.open_app("calls")
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
