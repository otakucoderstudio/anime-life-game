extends SceneTree
# WHAT RENDERED THE SLAB. A ray from the room_Z camera through the slab's own pixels, reported as the thing that was hit:
# node name, path, owning scene, shape size and the world AABB. Plus the identity of the two models loaded in that frame.
var m: Node
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m._fading = true
	for c in m.get_children():
		if c is CanvasLayer: c.visible = false
	m.enter("et_house_1_int", Vector3(0, 0.1, -20))
	for i in 20: await physics_frame
	var org: Vector3 = m.interior.global_position
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 62.0
	cam.look_at_from_position(org + Vector3(0.0, 1.55, -1.60), org + Vector3(0.0, 1.20, 3.39), Vector3.UP)
	cam.current = true
	for i in 6: await process_frame
	print("PROJ centre=%s hit=%s" % [str(cam.unproject_position(org + Vector3(0, 1.55, 0.0))), str(cam.unproject_position(org + Vector3(0.878, 1.676, 2.629)))])
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for px in [Vector2(515, 300), Vector2(515, 400), Vector2(515, 470)]:
		var o: Vector3 = cam.project_ray_origin(px)
		var d: Vector3 = cam.project_ray_normal(px)
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 30.0)
		var hit: Dictionary = sp.intersect_ray(q)
		if hit.is_empty():
			print("RAY %s MISS" % str(px)); continue
		var col: Object = hit["collider"]
		var pos: Vector3 = hit["position"]
		var owner_scene := ""
		var shp := ""
		var n := col as Node
		if n != null:
			owner_scene = String(n.scene_file_path)
			var sid := ""
			if n is CollisionObject3D:
				for ow in (n as CollisionObject3D).get_shape_owners():
					if (n as CollisionObject3D).shape_owner_get_shape_count(ow) > 0:
						var s0 = (n as CollisionObject3D).shape_owner_get_shape(ow, 0)
						if s0 is BoxShape3D: shp = "box %.3f x %.3f x %.3f" % [(s0 as BoxShape3D).size.x, (s0 as BoxShape3D).size.y, (s0 as BoxShape3D).size.z]
						elif s0 is ConcavePolygonShape3D: shp = "trimesh faces=%d" % (s0 as ConcavePolygonShape3D).get_faces().size()
						elif s0 != null: shp = s0.get_class()
					break
		print("RAY %s hit node=%s path=%s scene=%s %s" % [str(px), String(n.name) if n != null else "?", String(n.get_path()) if n != null else "?", owner_scene, shp])
		print("RAY %s point local x=%.3f y=%.3f z=%.3f  global %s" % [str(px), pos.x - org.x, pos.y - org.y, pos.z - org.z, str(pos)])
	# identity of the models actually loaded
	for nm in ["et_house_1_int", "et_house_1_sand_shed_v2"]:
		var found := false
		for node in m.interior.find_children("*", "Node3D", true, false):
			if String(node.name).begins_with(nm):
				var p: String = String(node.scene_file_path)
				if p == "": continue
				var f := FileAccess.open(p, FileAccess.READ)
				var vc := 0; var tc := 0
				for mi in (node as Node3D).find_children("*", "MeshInstance3D", true, false):
					for s in (mi as MeshInstance3D).mesh.get_surface_count():
						var arr = (mi as MeshInstance3D).mesh.surface_get_arrays(s)
						vc += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
						var idx = arr[Mesh.ARRAY_INDEX]
						tc += (idx.size() / 3) if idx != null else ((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
				print("MODEL %s path=%s sha256=%s verts=%d tris=%d" % [nm, p, FileAccess.get_sha256(p), vc, tc])
				found = true
				break
		if not found: print("MODEL %s NOT LOADED" % nm)
	quit()
