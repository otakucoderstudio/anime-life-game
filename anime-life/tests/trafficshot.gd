extends SceneTree
# desktop software render of the traffic: puts the cars near the spawn and shoots, writes /tmp/al_traffic.png, prints draws/prims
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	var p = m.player
	p.set_physics_process(false)
	for i in m.traffic.cars.size():
		var c = m.traffic.cars[i]
		c.t = 10.0 + i * 8.0 if c.r.axis == "z" else 100.0
		c.v = 0.0
	var cam: Camera3D = p.cam
	cam.top_level = true; cam.fov = 60
	p.global_position = Vector3(0, 0.1, 30)
	cam.global_position = Vector3(-1.5, 2.2, 4.0)
	cam.look_at(Vector3(2, 1, -25), Vector3.UP)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al_traffic.png")
	var rs := RenderingServer
	print("TRAFFIC cars=", m.traffic.cars.size(), " draws=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
