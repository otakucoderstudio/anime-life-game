# EVERY MESH THE RAY COULD MEET, HIDDEN ONE AT A TIME. The room's own children were all innocent, so the search widens to
# every MeshInstance3D in the scene whose bounding box the ray through the line's pixel actually crosses. The one whose
# removal takes the brightness away is the one drawing it.
extends SceneTree
func _grab() -> Image:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_viewport().get_texture().get_image()
func _patch(img: Image) -> float:
	var s := 0.0; var n := 0
	for x in range(498, 511):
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
	var cam: Camera3D = null
	for cc in p.find_children("*", "Camera3D", true, false): cam = cc
	var vp := Vector2(504.0, 400.0)
	var from := cam.project_ray_origin(vp)
	var nrm := cam.project_ray_normal(vp)
	var base: float = _patch(await _grab())
	print("H1LINE4 base patch %.3f" % base)
	var cand: Array = []
	for mi in root.find_children("*", "GeometryInstance3D", true, false):
		var m3 := mi as GeometryInstance3D
		if not m3.is_visible_in_tree(): continue
		var ab: AABB = m3.global_transform * m3.get_aabb()
		if ab.intersects_ray(from, nrm) != null: cand.append(m3)
	print("H1LINE4 candidates on the ray: %d of %d meshes" % [cand.size(), root.find_children("*", "GeometryInstance3D", true, false).size()])
	for m3 in cand:
		m3.visible = false
		var v: float = _patch(await _grab())
		var chain := String(m3.name)
		var par: Node = m3.get_parent()
		while par != null and par != root:
			chain = String(par.name) + "/" + chain
			par = par.get_parent()
		print("H1LINE4 hide %-60s patch %.3f %s" % [chain, v, "CHANGED" if absf(v - base) > 0.005 else ""])
		m3.visible = true
	quit(0)
