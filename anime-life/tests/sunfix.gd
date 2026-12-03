extends SceneTree
# Shadow settings that remove the sawtooth at the cab partition top, on the real game settings.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var t = m.train
	t.set_process(false); t.dir = -1.0; t.z = t.stop_z_for(-1.0); t._place()
	for i in 3: await process_frame
	var car: Node3D = t._cars[0]
	var box := AABB(); var first := true
	var stack: Array = [car]
	while not stack.is_empty():
		var n = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				var b: AABB = (c as MeshInstance3D).global_transform * (c as MeshInstance3D).mesh.get_aabb()
				box = b if first else box.merge(b); first = false
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.fov = 62
	m.player.set_physics_process(false)
	var y: float = -4.0 + 1.35
	cam.global_position = Vector3(0.0, y, box.position.z + 5.0)
	cam.look_at(Vector3(0.0, y - 0.25, box.position.z + 0.8), Vector3.UP)
	var sun: DirectionalLight3D = m.sun
	var cases := [
		["base", 8.0, 10.0, 40.0, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS],
		["bias16", 16.0, 20.0, 40.0, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS],
		["near30", 8.0, 10.0, 30.0, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS],
		["split4", 8.0, 10.0, 60.0, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS],
	]
	for c in cases:
		sun.shadow_bias = c[1]; sun.shadow_normal_bias = c[2]
		sun.directional_shadow_max_distance = c[3]; sun.directional_shadow_mode = c[4]
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/sunfix_%s.png" % c[0])
		print("XX shot ", c[0])
	quit()
