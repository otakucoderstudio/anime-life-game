extends SceneTree
# desktop software renders: each traffic model at yaw 0 seen from +Z (behind, if its front faces -Z), /tmp/al_veh_<model>.png
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	var p = m.player; p.set_physics_process(false); p.global_position = Vector3(0, 0.1, 200)
	var T = m.traffic
	for c in T.cars: c.n.visible = false
	var cam: Camera3D = p.cam
	cam.top_level = true; cam.fov = 50
	for mdl in T.MODELS:
		var n := Node3D.new(); m.add_child(n)
		var inst = load(T.DIR + mdl + ".glb").instantiate(); n.add_child(inst)
		if mdl in T.FRONT_PLUS_Z: inst.rotation_degrees.y = 180.0
		n.position = Vector3(0, 0, -60)
		cam.global_position = Vector3(2.5, 2.6, -50); cam.look_at(Vector3(0, 1.0, -60), Vector3.UP)
		for i in 3: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/al_veh_%s.png" % mdl)
		n.queue_free()
	quit()
