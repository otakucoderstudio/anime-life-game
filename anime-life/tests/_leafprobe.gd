extends SceneTree
const LOT := "G2"
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 45: await process_frame
	var dr := {}
	for d in m.doors:
		if String(d.get("lot", "")) == LOT: dr = d; break
	var p = m.player
	var dist = m.district
	var s: Dictionary = dist.leaf_slots[LOT]
	var li: MeshInstance3D = s["node"]
	print("PROBE leaf node %s global %s local %s visible %s" % [li.name, str(li.global_position), str(li.position), str(li.visible)])
	for c in li.get_children():
		print("PROBE  child %s %s" % [c.name, c.get_class()])
		if c is StaticBody3D:
			var sb := c as StaticBody3D
			print("PROBE  body layer %d mask %d global %s" % [sb.collision_layer, sb.collision_mask, str(sb.global_position)])
			for cs in sb.get_children():
				if cs is CollisionShape3D:
					print("PROBE   shape local %s size %s" % [str((cs as CollisionShape3D).position), str(((cs as CollisionShape3D).shape as BoxShape3D).size)])
	print("PROBE player layer %d mask %d" % [p.collision_layer, p.collision_mask])
	dist.leaf_slide(LOT, false)
	for i: int in 40: await process_frame
	print("PROBE after shut: leaf local %s global %s" % [str(li.position), str(li.global_position)])
	var dx := float(dr.p[0]); var dz := float(dr.p[2])
	var q := PhysicsRayQueryParameters3D.create(Vector3(dx, 1.00, dz - 1.20), Vector3(dx, 1.00, dz + 1.20))
	q.collide_with_areas = true
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	print("PROBE ray through the shut doorway at y 1.00: %s" % (str(hit.get("collider")) + " at " + str(hit.get("position")) if not hit.is_empty() else "NOTHING HIT"))
	quit(0)
