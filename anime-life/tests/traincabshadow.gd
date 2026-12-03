extends SceneTree
# Same cab-wall framing: shadows on, shadows off, and shadows on with a bigger bias,
# to tell shadow acne from geometry z-fighting and to show an engine-side fix.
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
	var lights: Array = m.find_children("*", "Light3D", true, false)
	for l in lights:
		var li := l as Light3D
		print("XX light ", li.name, " ", li.get_class(), " shadow=", li.shadow_enabled, " bias=", li.shadow_bias, " normal_bias=", li.shadow_normal_bias)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/lead_shadow_on.png")
	# bigger bias on the same light
	for l in lights:
		var li := l as Light3D
		li.shadow_bias = 4.0
		li.shadow_normal_bias = 6.0
		if li is DirectionalLight3D:
			(li as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			(li as DirectionalLight3D).directional_shadow_max_distance = 60.0
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/lead_shadow_bias.png")
	for l in lights:
		var lb := l as Light3D
		lb.shadow_bias = 8.0
		lb.shadow_normal_bias = 10.0
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/lead_shadow_bias8.png")
	for l in lights:
		var li2 := l as Light3D
		li2.shadow_bias = 8.0
		li2.shadow_normal_bias = 10.0
		li2.light_angular_distance = 1.2
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/lead_shadow_soft.png")
	for l in lights:
		(l as Light3D).shadow_enabled = false
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/lead_shadow_off.png")
	print("XX lights toggled ", lights.size())
	quit()
