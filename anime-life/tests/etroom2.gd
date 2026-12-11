extends SceneTree
# Is the built house walkable from the door? Rays from the spawn point in eight directions, in the room's own space.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m.enter("et_house_1_int", Vector3.ZERO)
	for i in 25: await physics_frame
	var it = m.interior
	if it == null: print("ETROOM2 no interior"); quit(); return
	var org: Vector3 = it.global_position
	var sp: Vector3 = it.spawn_point()
	print("ETROOM2 interior at %s spawn %s solids %d" % [str(org), str(sp), it.solids.size()])
	var st: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	var eye := sp + Vector3(0, 0.9, 0)
	for d in [Vector3(0,0,-1), Vector3(0,0,1), Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,1,0), Vector3(0,-1,0)]:
		var q := PhysicsRayQueryParameters3D.create(eye, eye + d * 3.0)
		var h := st.intersect_ray(q)
		print("   ray %s -> %s" % [str(d), ("%.3f m" % eye.distance_to(h.position)) if not h.is_empty() else "clear 3 m"])
	# what is at the spawn? list solids within 1.2 m of it in room space
	var loc := sp - org
	for s in it.solids:
		var p: Vector3 = s.p; var sz: Vector3 = s.s
		var d := Vector3(maxf(absf(loc.x - p.x) - sz.x * 0.5, 0.0), maxf(absf(loc.y - p.y) - sz.y * 0.5, 0.0), maxf(absf(loc.z - p.z) - sz.z * 0.5, 0.0)).length()
		if d < 1.0: print("   solid near spawn: p %s size %s gap %.3f" % [str(p), str(sz), d])
	quit()
