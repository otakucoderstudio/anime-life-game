extends SceneTree
# Inside the lead car looking at both end walls (the cab side): /downloads/lead_cab_<end>.png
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
	print("XX lead box ", box.position, " .. ", box.end)
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.fov = 62
	m.player.set_physics_process(false)
	var cz: float = (box.position.z + box.end.z) * 0.5
	var y: float = -4.0 + 1.35
	var shots := [
		["north", Vector3(0.0, y, cz + 5.0), Vector3(0.0, y - 0.15, box.position.z + 0.4)],
		["south", Vector3(0.0, y, cz - 5.0), Vector3(0.0, y - 0.15, box.end.z - 0.4)],
		["wall", Vector3(1.0, y, cz - 3.0), Vector3(-0.6, y - 0.3, box.end.z - 0.6)],
		["cabclose", Vector3(0.0, y, box.position.z + 5.0), Vector3(0.0, y - 0.25, box.position.z + 0.8)],
		["topjunction", Vector3(0.0, y - 0.55, box.position.z + 2.6), Vector3(0.0, y + 0.45, box.position.z + 1.0)],
		["cabside", Vector3(-1.1, y, box.position.z + 3.4), Vector3(0.5, y - 0.4, box.position.z + 0.9)],
	]
	for s in shots:
		cam.global_position = s[1]
		cam.look_at(s[2], Vector3.UP)
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/lead_cab_%s.png" % s[0])
	print("XX done")
	quit()
