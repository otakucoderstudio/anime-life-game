extends SceneTree
# phone home grid, to see the app tiles at phone size
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var ph = root.find_child("PhoneHost", true, false)
	ph.open()
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
