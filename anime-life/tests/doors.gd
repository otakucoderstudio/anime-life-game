extends SceneTree
# Enters every interior through its street door, shoots it, then walks out the exit. Prints DOOR lines.
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m); Input.action_press("ui_accept")  # doors open on tap/accept now; held so the walk tests keep entering
	for i in 5: await process_frame
	m.player.set_physics_process(false)
	for dr in m.doors:
		m.player.global_position = Vector3(dr.p[0], 0.1, dr.p[2])
		for i in 12:
			m.player.touch._open = true  # tap the Open button (Space/accept no longer opens doors)
			await physics_frame
		var ok_in: bool = (m.inside_kind == dr.kind)
		var cam: Camera3D = m.player.cam
		if ok_in:
			m.player.set_physics_process(true)
			for i in 20: await process_frame
			m.player.set_physics_process(false)
			var rs := RenderingServer
			print("INTERIOR ", dr.kind, " draws=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			var sp: Dictionary = m.interior_specs[dr.kind]
			cam.global_position = m.interior.global_position + Vector3(0, 7.5, sp.hz + 2.0)
			cam.look_at(m.interior.global_position + Vector3(0, 0.5, -0.5), Vector3.UP)
			cam.fov = 60
			for i in 3: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/al_in_%s.png" % dr.kind)
			# walk to the exit: teleport next to the door wall inside
			m.player.global_position = m.interior.global_position + Vector3(sp.door_x, 0.1, -float(sp.hz) + 0.2)
			for i in 6:
				m.player.touch._open = true
				await process_frame
		print("DOOR ", dr.kind, " entered=", ok_in, " exited=", m.inside_kind == "", " pos=", m.player.global_position)
	quit()
