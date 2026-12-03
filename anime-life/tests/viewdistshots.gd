extends SceneTree
# Shots for the zone shadow reach: the mall lot east of x 100 gets the long reach, Main Street keeps the short one.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 14: await process_frame
	var p = m.player
	var cam: Camera3D = p.cam
	cam.top_level = true; cam.fov = 55.0
	var views := [
		["mall", Vector3(106.0, 0.3, -33.0), Vector3(104.0, 3.4, -31.0), Vector3(152.0, 6.0, -53.0)],
		["street", Vector3(0.0, 0.3, 20.0), Vector3(0.0, 2.6, 18.0), Vector3(0.0, 3.0, -40.0)],
	]
	for v in views:
		p.teleport(v[1])
		for i in 8: await physics_frame
		cam.global_position = v[2]; cam.look_at(v[3], Vector3.UP)
		for i in 30: await process_frame
		var dc := 0.0; var pr := 0.0
		var n := 15
		for i in n:
			await process_frame
			dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		print("XX %-7s player x %6.1f  shadow %5.1f m  draws %5.0f  prims %8.0f" % [v[0], p.global_position.x, m.sun.directional_shadow_max_distance, dc / n, pr / n])
		root.get_viewport().get_texture().get_image().save_png("/downloads/zone_%s.png" % v[0])
	quit()
