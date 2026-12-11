extends SceneTree
var m: Node
var pl: CharacterBody3D
var org: Vector3
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	pl = m.player
	org = m.interior.global_position
	pl.yaw = 0.0
	pl.teleport(org + Vector3(1.40, 0.34, 2.60))
	for i in 20: await physics_frame
	pl.touch.move = Vector2(0, -1)
	for i in 200:
		await physics_frame
		if [60, 65, 70].has(i) and pl.get_slide_collision_count() > 0:
			for ci in range(pl.get_slide_collision_count()):
				var col := pl.get_slide_collision(ci)
				print("COLL f%d with %s normal %s at %s" % [i, str(col.get_collider().name), str(col.get_normal()), str(col.get_position() - org)])
				var _sb = col.get_collider()
				print("  SBDUMP %s class %s parent %s children %d" % [_sb.name, _sb.get_class(), (str(_sb.get_parent().name) if _sb.get_parent() else "none"), _sb.get_child_count()])
				for ch in _sb.get_children():
					var shp = (ch as CollisionShape3D).shape if ch is CollisionShape3D else null
					var sc := "null" if shp == null else shp.get_class()
					var extra := ""
					if shp is BoxShape3D: extra = "size %s global %s" % [str((shp as BoxShape3D).size), str((ch as Node3D).global_position)]
					elif shp is ConcavePolygonShape3D: extra = "faces %d" % (shp as ConcavePolygonShape3D).get_faces().size()
					elif shp is WorldBoundaryShape3D: extra = "plane %s d %.4f" % [str((shp as WorldBoundaryShape3D).plane.normal), (shp as WorldBoundaryShape3D).plane.d]
					print("    child %s class %s shape %s %s" % [ch.name, ch.get_class(), sc, extra])
		if i % 10 == 0:
			var p := pl.global_position - org
			print("DBG f%3d x %.3f y %.4f z %.3f onfloor %s vy %.2f" % [i, p.x, p.y, p.z, str(pl.is_on_floor()), pl.velocity.y])
	pl.touch.move = Vector2.ZERO
	var sp := pl.get_world_3d().direct_space_state
	for h in [0.02, 0.06, 0.12, 0.3]:
		var q := PhysicsRayQueryParameters3D.create(org + Vector3(1.461, 1.5050 + h, 0.185), org + Vector3(1.461, 1.5050 + h, -1.0))
		q.exclude = [pl.get_rid()]
		var r := sp.intersect_ray(q)
		if r.is_empty():
			print("RAY h %.1f : nothing" % h)
		else:
			var c = r.collider
			print("RAY h %.2f : hit at z %.4f y %.4f n %s collider %s" % [h, r.position.z - org.z, r.position.y - org.y, str(r.normal), str(c.name)])
	# also down-cast to see what he stands on
	var q2 := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, 0.05, 0), pl.global_position + Vector3(0, -1.0, 0))
	q2.exclude = [pl.get_rid()]
	var r2 := sp.intersect_ray(q2)
	if not r2.is_empty():
		print("STAND on %s at y %.4f normal %s path %s" % [str(r2.collider.name), r2.position.y - org.y, str(r2.normal), str(r2.collider.get_path())])
	else:
		print("STAND on nothing")
	quit()
