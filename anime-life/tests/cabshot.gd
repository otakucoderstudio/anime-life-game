extends SceneTree
# view from the driver eye with the whole car mesh visible. env OUT, HIDE (1 = hide cab_props)
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 5: await process_frame
	var car = m.car
	car.mesh.visible = true
	if car.cab != null: car.cab.visible = OS.get_environment("HIDE") != "1"
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.fov = 75
	cam.global_position = car.to_global(car.EYE)
	cam.global_basis = car.global_basis
	cam.rotate_object_local(Vector3.RIGHT, deg_to_rad(float(OS.get_environment("PITCH") if OS.get_environment("PITCH") != "" else "-8")))
	m.player.set_physics_process(false)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
