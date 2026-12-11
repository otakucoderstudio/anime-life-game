extends SceneTree
# hood, trunk and fuel flap open and close on the parked car. env OUT prefix
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var c = m.car; var fails := 0
	var ap: AnimationPlayer = c.mesh.get_node("AnimationPlayer")
	var cam: Camera3D = m.player.cam
	m.player.teleport(c.to_global(Vector3(0, 0.1, -2.3)))
	for i in 4: await physics_frame
	var near: String = c._near_part(m.player.global_position)
	print("CARPARTS near front = ", near, " label ", c._part_label(near)); if near != "hood_open": fails += 1
	for k in ["hood_open", "trunk_open", "flap_open"]: c._toggle_part(k)
	await create_timer(1.3).timeout
	for k in ["hood_open", "trunk_open", "flap_open"]: if not c._parts_open[k]: fails += 1
	print("CARPARTS label after open ", c._part_label("hood_open"))
	cam.top_level = true; cam.fov = 60; m.player.set_physics_process(false)
	var tag := OS.get_environment("OUT")
	if tag != "":
		cam.global_position = c.to_global(Vector3(-3.2, 2.4, -3.8)); cam.look_at(c.to_global(Vector3(0, 0.9, 0)), Vector3.UP)
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png(tag + "front.png")
		cam.global_position = c.to_global(Vector3(-3.4, 2.4, 3.9)); cam.look_at(c.to_global(Vector3(-0.5, 0.9, 1.0)), Vector3.UP)
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png(tag + "rear.png")
	for k in ["hood_open", "trunk_open", "flap_open"]: c._toggle_part(k)
	await create_timer(1.3).timeout
	for k in ["hood_open", "trunk_open", "flap_open"]: if c._parts_open[k]: fails += 1
	print("CARPARTS DONE fails=", fails)
	quit()
