extends SceneTree
# the coupling between two cars, framed from the train itself: the bellows must look the same after the merge
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 10: await process_frame
	var t = m.get_node_or_null("Train")
	var car: Node3D = t._cars[1]
	var cp: Vector3 = car.global_position
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.far = 900.0; cam.fov = 55
	m.player.set_physics_process(false)
	cam.global_position = Vector3(cp.x + 9.0, cp.y + 9.0, cp.z - 10.0)
	cam.look_at(Vector3(cp.x, cp.y + 1.6, cp.z + 10.0), Vector3.UP)
	cam.current = true
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/train_coupling.png")
	print("TS saved car=(%.1f,%.1f,%.1f)" % [cp.x, cp.y, cp.z])
	quit()
