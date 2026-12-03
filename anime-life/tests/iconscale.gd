extends SceneTree
# phone app grid at the three icon sizes, and the Settings row that sets it
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var ph = root.find_child("PhoneHost", true, false)
	ph.open()
	for size in [1.0, 1.15, 1.3]:
		ph._icon_scale = size
		ph._layout(); ph.open_app("home")
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/icons_%d.png" % int(size * 100))
		print("IS grid at ", size, " children ", ph.content.get_child_count())
	ph._icon_scale = 1.15
	ph._layout(); ph.open_app("settings")
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/icons_settings.png")
	print("IS settings children ", ph.content.get_child_count())
	print("IS PASS")
	quit()
