extends SceneTree
# Mall v11 shots from the live map: the avenue frontage, a corner, the atrium inside, the escalator, and the LOD at
# distance. Also prints draws/primitives per view and the collision body's shape count.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 14: await process_frame
	var p = m.player
	p.set_physics_process(false)
	print("XX mall body shapes %d, detail geos %d, light geos %d" % [m.mall.body.get_child_count(), m.mall.detail.find_children("*", "GeometryInstance3D", true, false).size(), m.mall.light.find_children("*", "GeometryInstance3D", true, false).size()])
	var cam: Camera3D = p.cam
	cam.top_level = true; cam.fov = 55.0
	var views := [
		["avenue", Vector3(146.0, 1.7, -30.0), Vector3(146.0, 8.0, -60.0)],
		["corner", Vector3(108.0, 5.0, -26.0), Vector3(146.0, 7.0, -62.0)],
		["walkway", Vector3(114.0, 1.7, -47.0), Vector3(160.0, 2.0, -47.5)],
		["atrium", Vector3(146.0, 6.0, -60.0), Vector3(146.0, 2.0, -85.0)],
		["top", Vector3(146.0, 90.0, -18.0), Vector3(146.0, 0.0, -70.0)],
		["lod100", Vector3(146.0, 12.0, 20.0), Vector3(146.0, 8.0, -70.0)],
	]
	for v in views:
		cam.global_position = v[1]; cam.look_at(v[2], Vector3.UP)
		for i in 16: await process_frame
		var dc := 0.0; var pr := 0.0
		var n := 8
		for i in n:
			await process_frame
			dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		print("XX %-10s draws %5.0f  prims %8.0f" % [v[0], dc / n, pr / n])
		root.get_viewport().get_texture().get_image().save_png("/downloads/mall11_%s.png" % v[0])
	quit()
