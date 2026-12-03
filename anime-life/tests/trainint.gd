extends SceneTree
# Inside-the-car views with the installed lining: /downloads/train_in_<n>.png (desktop render)
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var t = m.train
	t.set_process(false); t.dir = -1.0; t.z = t.stop_z_for(-1.0); t._place()
	for i in 3: await process_frame
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.fov = 62
	m.player.set_physics_process(false)
	var idx: int = int(OS.get_environment("CAR") if OS.get_environment("CAR") != "" else "1")
	var car: Node3D = t._cars[idx]
	var box := AABB()
	var first := true
	var stack: Array = [car]
	while not stack.is_empty():
		var n = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				var b: AABB = (c as MeshInstance3D).global_transform * (c as MeshInstance3D).mesh.get_aabb()
				box = b if first else box.merge(b)
				first = false
	print("XX car ", idx, " box ", box.position, " .. ", box.end)
	var nm := []
	for c in car.get_children(): nm.append(c.name)
	print("XX parts ", nm)
	var floor_y: float = -4.0                              # car floor sits level with the platform deck
	var cz: float = (box.position.z + box.end.z) * 0.5
	var half: float = (box.end.z - box.position.z) * 0.5
	var shots := [
		["aisle", Vector3(0.0, floor_y + 1.35, cz + half - 2.0), Vector3(0.0, floor_y + 1.2, cz - half + 1.0)],
		["seat", Vector3(-0.2, floor_y + 1.35, cz - 2.0), Vector3(-1.3, floor_y + 0.6, cz - 3.2)],
		["berth", Vector3(0.2, floor_y + 1.35, cz + 2.5), Vector3(1.3, floor_y + 1.0, cz + 4.0)],
	]
	for s in shots:
		cam.global_position = s[1]
		cam.look_at(s[2], Vector3.UP)
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/train_in_%s_%s.png" % [idx, s[0]])
	print("XX done")
	quit()
