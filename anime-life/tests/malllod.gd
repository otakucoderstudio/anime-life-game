extends SceneTree
# Does the mall's LOD actually swap? Measures primitives with the detail model and the light model forced off, close
# (40 m) and far (120 m). The detail is 27,888 tris and the light 13,444, so the deltas name which one is drawn.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var p = m.player
	p.set_physics_process(false)
	var detail: GeometryInstance3D = null
	var light: GeometryInstance3D = null
	for g in m.mall.detail.find_children("*", "GeometryInstance3D", true, false): detail = g
	for g in m.mall.light.find_children("*", "GeometryInstance3D", true, false): light = g
	var cam: Camera3D = p.cam
	cam.top_level = true; cam.fov = 55.0
	for spot in [["close", Vector3(146.0, 8.0, -25.0)], ["far", Vector3(146.0, 10.0, 55.0)]]:
		cam.global_position = spot[1]
		cam.look_at(Vector3(146.0, 8.0, -69.5), Vector3.UP)
		for i in 16: await process_frame
		var base := _prims()
		light.visible = false
		for i in 3: await process_frame
		var no_light := _prims()
		light.visible = true
		detail.visible = false
		for i in 3: await process_frame
		var no_detail := _prims()
		detail.visible = true
		for i in 2: await process_frame
		var dist: float = Vector2(spot[1].x - 146.0, spot[1].z + 69.5).length()
		print("XX %-5s camera %.0f m from the mall: base prims %d, light off %d (light draws %d), detail off %d (detail draws %d)" % [spot[0], dist, base, no_light, base - no_light, no_detail, base - no_detail])
	quit()

func _prims() -> int:
	return int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
