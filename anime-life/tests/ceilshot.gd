extends SceneTree
# Renders from inside interiors looking up: /downloads/al_ceilfinal_<kind>.png (desktop software render)
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 5: await process_frame
	for k in ["supermarket", "bakery", "home", "library", "school_classroom", "cafe"]:
		m.enter(k, Vector3(0, 0.1, 0))
		for i in 20: await physics_frame
		m.player.pitch = 0.6
		for i in 8: await physics_frame
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_ceilfinal_%s.png" % k)
		m.exit_interior()
		for i in 5: await physics_frame
	quit()
