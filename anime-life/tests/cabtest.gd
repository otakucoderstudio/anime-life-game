extends SceneTree
# Which element makes the sawtooth at the cab partition top?
# Matrix: shadows on/off x lining visible/hidden, same framing every time.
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
	var lining: Node3D = null
	for c in car.get_children():
		if String(c.name).contains("lining"): lining = c
	var lights: Array = m.find_children("*", "Light3D", true, false)
	print("XX lining node ", lining != null and lining.name)
	for shadows in [true, false]:
		for lin in [true, false]:
			for l in lights: (l as Light3D).shadow_enabled = shadows
			if lining != null: lining.visible = lin
			for i in 8: await process_frame
			var tag: String = ("sh" if shadows else "nosh") + ("_lin" if lin else "_nolin")
			root.get_viewport().get_texture().get_image().save_png("/downloads/cabtest_%s.png" % tag)
			print("XX shot ", tag)
	quit()
