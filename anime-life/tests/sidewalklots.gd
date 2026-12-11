extends SceneTree
# sidewalk colliders must not run under shop/house/apartment/school lots; top-down render with the buildings hidden. env OUT
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v4.json"))
	var rects := []
	for l in map.lots:
		var nm := String(l.name)
		if String(l.kind) == "numbered" or String(l.kind) == "school" or nm.begins_with("house_") or nm.begins_with("lane_house") or nm.begins_with("apartment"): rects.append([float(l.x0), float(l.x1), float(l.z0), float(l.z1), nm])
	var bad := 0; var n := 0
	for b in m.district.find_children("*", "StaticBody3D", true, false):
		for c in b.get_children():
			if not (c is CollisionShape3D and c.shape is BoxShape3D): continue
			var sz: Vector3 = c.shape.size
			if absf(sz.y - 0.35) > 0.01: continue
			n += 1
			var p: Vector3 = (c as CollisionShape3D).global_position
			for r in rects:
				var ox := minf(p.x + sz.x / 2, r[1]) - maxf(p.x - sz.x / 2, r[0]); var oz := minf(p.z + sz.z / 2, r[3]) - maxf(p.z - sz.z / 2, r[2])
				if ox > 0.06 and oz > 0.06: bad += 1; print("SW overlap ", r[4], " ", ox, " ", oz)
	print("SW boxes ", n, " overlaps ", bad)
	if OS.get_environment("OUT") != "":
		for nd in m.district.get_children():
			if nd.name == "Lots": nd.visible = false
		for g in m.find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).visibility_range_end = 0.0
		var cam: Camera3D = m.player.cam
		cam.top_level = true; cam.far = 3000.0; cam.fov = 50
		cam.global_position = Vector3(0, 60, -45); cam.look_at(Vector3(0, 0, -45), Vector3.UP, true)
		cam.rotation_degrees = Vector3(-90, 0, 0)
		for nd in m.get_children():
			if nd is DirectionalLight3D: nd.light_energy = 0.0
			if nd is WorldEnvironment: nd.environment.ambient_light_energy = 1.0; nd.environment.fog_enabled = false
		m.player.set_physics_process(false)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	print("SW ", "PASS" if bad == 0 and n > 0 else "FAIL")
	quit()
