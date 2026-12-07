extends SceneTree
var m: Node
var org: Vector3
var cam: Camera3D

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	org = m.interior.global_position
	for c in m.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	cam = Camera3D.new(); root.add_child(cam); cam.near = 0.05; cam.far = 200.0; cam.fov = 70.0
	cam.global_position = org + Vector3(1.85, 4.98, 2.20)
	cam.look_at(org + Vector3(1.85, 2.20, -0.60), Vector3.UP)
	cam.make_current()
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var w := img.get_width(); var h := img.get_height()
	var darkest := 9.0
	for y in range(0, h, 4):
		for x in range(0, w, 4):
			var c0 := img.get_pixel(x, y)
			darkest = min(darkest, c0.r + c0.g + c0.b)
	print("DARK darkest sampled sum %.3f" % darkest)
	var sx := 0.0; var sy := 0.0; var n := 0
	var minx := w; var maxx := 0; var miny := h; var maxy := 0
	for y in range(int(h * 0.20), int(h * 0.90)):
		for x in range(int(w * 0.05), int(w * 0.95)):
			var col := img.get_pixel(x, y)
			if col.r + col.g + col.b < darkest + 0.06:
				sx += x; sy += y; n += 1
				minx = min(minx, x); maxx = max(maxx, x); miny = min(miny, y); maxy = max(maxy, y)
	if n == 0:
		print("DARK no dark pixels found")
		quit(); return
	var cx := sx / n; var cy := sy / n
	print("DARK %d dark px, centroid (%.1f, %.1f) of %dx%d, bbox x %d..%d y %d..%d" % [n, cx, cy, w, h, minx, maxx, miny, maxy])
	var pts := [Vector2(cx, cy), Vector2(minx + 4, (miny + maxy) * 0.5), Vector2(maxx - 4, (miny + maxy) * 0.5), Vector2((minx + maxx) * 0.5, miny + 4), Vector2((minx + maxx) * 0.5, maxy - 4)]
	for p in pts:
		var o := cam.project_ray_origin(p)
		var d := cam.project_ray_normal(p)
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 60.0)
		var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			print("DARK px (%.0f, %.0f) no hit" % [p.x, p.y])
			continue
		var col: Object = hit.collider
		var node: Node = col as Node
		var size := Vector3.ZERO
		var owner_name := ""
		var mi: MeshInstance3D = null
		if node is MeshInstance3D: mi = node
		elif node.get_parent() is MeshInstance3D: mi = node.get_parent()
		if mi != null:
			size = mi.get_aabb().size
			owner_name = str(mi.name)
		print("DARK px (%.0f, %.0f) hits %s at world (%.4f, %.4f, %.4f) local (%.4f, %.4f, %.4f) meshnode %s size (%.4f, %.4f, %.4f) dist %.3f" % [p.x, p.y, str(node.name), hit.position.x, hit.position.y, hit.position.z, hit.position.x - org.x, hit.position.y - org.y, hit.position.z - org.z, owner_name, size.x, size.y, size.z, o.distance_to(hit.position)])
	print("DARK done")
	quit()
