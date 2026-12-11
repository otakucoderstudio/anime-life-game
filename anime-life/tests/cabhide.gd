extends SceneTree
# driver eye view with named car nodes hidden. env OUT, HIDE=name1,name2
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 5: await process_frame
	var car = m.car
	for n in OS.get_environment("HIDE").split(",", false):
		var nd = car.mesh.find_child(n, true, false)
		if nd != null: nd.visible = false
		else: print("no node ", n)
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.fov = 75
	cam.global_position = car.to_global(car.EYE); cam.global_basis = car.global_basis
	cam.rotate_object_local(Vector3.RIGHT, deg_to_rad(-8))
	m.player.set_physics_process(false)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
