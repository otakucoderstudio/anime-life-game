extends SceneTree
# desktop software render of the first-person view: /downloads/al_fp.png
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 5: await process_frame
	var p = m.player
	p.teleport(Vector3(0, 0.1, -60)); p.yaw = 0.0; p.pitch = -0.05
	for i in 20: await physics_frame
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/al_fp.png")
	quit()
