extends SceneTree
# desktop software render of the player character (standing and mid-stride), writes /tmp/al_char_*.png and prints draws/prims
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	var p = m.player
	p.set_third_person(true)   # there is a body to render only in third person
	print("CHAR body=", p.body != null)
	p.set_physics_process(false)
	var cam: Camera3D = p.cam
	cam.top_level = true; cam.fov = 40
	cam.global_position = p.global_position + Vector3(2.0, 1.5, -3.2)
	cam.look_at(p.global_position + Vector3(0, 0.9, 0), Vector3.UP)
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al_char_stand.png")
	print("CHAR anim idle=", p.body.current)
	for i in 12: p.body.animate(3.0, 0.016); await process_frame
	print("CHAR anim walk=", p.body.current, " ap_playing=", p.body.ap.is_playing(), " pos=", p.body.ap.current_animation_position)
	await create_timer(0.4).timeout
	root.get_viewport().get_texture().get_image().save_png("/tmp/al_char_walk.png")
	p.body.animate(5.0, 0.016); await create_timer(0.4).timeout
	print("CHAR anim run=", p.body.current)
	root.get_viewport().get_texture().get_image().save_png("/tmp/al_char_run.png")
	var rs := RenderingServer
	print("CHAR draws=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
