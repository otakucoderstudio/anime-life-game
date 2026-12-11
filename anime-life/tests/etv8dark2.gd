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
	var pts := [Vector2(300, 500), Vector2(300, 470), Vector2(100, 480), Vector2(650, 490), Vector2(520, 620)]
	for p in pts:
		var o := cam.project_ray_origin(p)
		var d := cam.project_ray_normal(p)
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 60.0)
		var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty(): print("DARK2 px %s no hit" % str(p)); continue
		var node: Node = hit.collider as Node
		var chain := str(node.name)
		var cur := node.get_parent()
		var depth := 0
		while cur != null and depth < 4:
			chain += " < " + str(cur.name) + " (" + cur.get_class() + ")"
			cur = cur.get_parent(); depth += 1
		print("DARK2 px %s hit %s | local (%.4f, %.4f, %.4f) | chain %s | owner %s" % [str(p), str(node.name), hit.position.x - org.x, hit.position.y - org.y, hit.position.z - org.z, chain, str(node.owner.name) if node.owner != null else "none"])
	# which mesh node owns geometry at the beam
	var probe := org + Vector3(1.3360, 4.0955, 1.8560)
	var found := 0
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var aabb: AABB = mi.global_transform * mi.get_aabb()
		if aabb.has_point(probe):
			print("DARK2 mesh %s contains the probe | aabb pos (%.4f, %.4f, %.4f) size (%.4f, %.4f, %.4f) | path %s" % [str(mi.name), aabb.position.x - org.x, aabb.position.y - org.y, aabb.position.z - org.z, aabb.size.x, aabb.size.y, aabb.size.z, str(m.interior.get_path_to(mi))])
			found += 1
	print("DARK2 %d mesh nodes contain the probe" % found)
	print("DARK2 done")
	quit()
