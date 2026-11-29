extends SceneTree
# desktop software render of the player character (standing and mid-stride), writes /tmp/al_char_*.png and prints draws/prims
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	var p = m.player
	print("CHAR body=", p.body != null)
	p.set_physics_process(false)
	var cam: Camera3D = p.cam
	cam.top_level = true; cam.fov = 40
	cam.global_position = p.global_position + Vector3(2.0, 1.5, -3.2)
	cam.look_at(p.global_position + Vector3(0, 0.9, 0), Vector3.UP)
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al_char_stand.png")
	p.body.amp = 1.0; p.body._pose(0.6)
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al_char_walk.png")
	var rs := RenderingServer
	print("CHAR draws=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
