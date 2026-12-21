# FIND THE LINE IN THE FRAME, THEN NAME WHAT DRAWS IT. The brightest column in the frame is located at run time, a ray is
# cast through it, and every top-level child of the room is hidden in turn to see which one takes the brightness away.
extends SceneTree
func _grab() -> Image:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_viewport().get_texture().get_image()
func _col(img: Image) -> Array:
	var best_s := -1.0; var best_x := -1
	for x in range(380, 760):
		var s := 0.0
		for y in range(300, 500, 4):
			var c := img.get_pixel(x, y); s += (c.r + c.g + c.b) / 3.0
		if s > best_s: best_s = s; best_x = x
	return [best_x, best_s / 50.0]
func _patch(img: Image, x0: int, x1: int) -> float:
	var s := 0.0; var n := 0
	for x in range(x0, x1):
		for y in range(300, 500, 4):
			var c := img.get_pixel(x, y); s += (c.r + c.g + c.b) / 3.0; n += 1
	return s / n
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	var p = m.player
	var org: Vector3 = m.interior.global_position if m.interior != null else Vector3.ZERO
	p.teleport(org + Vector3(-2.45, 3.40, 1.70)); p.yaw = atan2(-1.0, 0.0)
	for i: int in 12: await process_frame
	var img: Image = await _grab()
	var c: Array = _col(img)
	print("H1LINE3 brightest column x=%d mean %.1f" % [int(c[0]), c[1]])
	print("H1LINE3 patch at the line %.2f, 20px left %.2f, 20px right %.2f" % [_patch(img, int(c[0]) - 6, int(c[0]) + 6), _patch(img, int(c[0]) - 26, int(c[0]) - 14), _patch(img, int(c[0]) + 14, int(c[0]) + 26)])
	var kids: Array = m.interior.get_children()
	var names := []
	for k in kids: names.append(String(k.name))
	print("H1LINE3 room children: %s" % str(names))
	# ray through the line
	var cam: Camera3D = null
	for cc in p.find_children("*", "Camera3D", true, false): cam = cc
	if cam != null:
		var vp := Vector2(float(c[0]), 400.0)
		var from := cam.project_ray_origin(vp)
		var nrm := cam.project_ray_normal(vp)
		var hit := cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + nrm * 40.0))
		if hit.is_empty(): print("H1LINE3 ray no hit")
		else:
			var pos: Vector3 = hit.position
			print("H1LINE3 ray hits %s at room-local (%.3f, %.3f, %.3f) normal (%.2f, %.2f, %.2f)" % [String(hit.collider.name), pos.x - org.x, pos.y, pos.z - org.z, hit.normal.x, hit.normal.y, hit.normal.z])
	for k in kids:
		var was: bool = (k as Node3D).visible
		(k as Node3D).visible = false
		var img2: Image = await _grab()
		print("H1LINE3 hide %-28s patch %.2f (was %.2f)" % [String(k.name), _patch(img2, int(c[0]) - 6, int(c[0]) + 6), _patch(img, int(c[0]) - 6, int(c[0]) + 6)])
		(k as Node3D).visible = was
	quit(0)
