extends SceneTree
# The east extension (x 112..240, z -186..14): ground views along the new street and avenue_1, plus a top-down.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var cam: Camera3D = m.player.cam
	cam.top_level = true
	m.player.set_physics_process(false)
	var shots := [
		["street_n", Vector3(176.0, 2.6, -12.0), Vector3(176.0, 1.6, -120.0), 62.0],
		["avenue_e", Vector3(118.0, 2.4, -38.75), Vector3(240.0, 1.8, -38.75), 62.0],
		["mall_look", Vector3(140.0, 12.0, -20.0), Vector3(180.0, 0.0, -120.0), 62.0],
		["top", Vector3(176.0, 210.0, -60.0), Vector3(176.0, 0.0, -86.0), 60.0],
		["top_wide", Vector3(60.0, 330.0, -40.0), Vector3(60.0, 0.0, -80.0), 60.0],
	]
	for s in shots:
		cam.fov = s[3]
		cam.global_position = s[1]
		cam.look_at(s[2], Vector3.UP)
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/east_" + s[0] + ".png")
		print("XX shot ", s[0])
	quit()
