extends SceneTree
# Ray-scans the walkable world on a grid for places where a ray from y=8 down hits nothing within 40 m (floor hole) or lands lower than -1.0 outside known stair/tunnel openings. Env X0 X1 Z0 Z1 STEP.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var sp = m.get_world_3d().direct_space_state
	var x0 := float(OS.get_environment("X0")); var x1 := float(OS.get_environment("X1")); var z0 := float(OS.get_environment("Z0")); var z1 := float(OS.get_environment("Z1")); var st := float(OS.get_environment("STEP"))
	var voids := []; var n := 0; var okset := {}
	var x := x0
	while x <= x1:
		var z := z0
		while z <= z1:
			var r = sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 8.0, z), Vector3(x, -40.0, z)))
			n += 1
			if r and r.position.y >= -1.0: okset[Vector2i(int(round(x / st)), int(round(z / st)))] = true
			if not r:
				voids.append(Vector3(x, 0, z))
				if OS.get_environment("ALL") != "": print("HOLE none ", x, " ", z)
			elif r.position.y < -1.0:
				voids.append(Vector3(x, r.position.y, z))
				if OS.get_environment("VERB") != "" and (OS.get_environment("ALL") != "" or (int(x) % 2 == 0 and int(z) % 4 == 0)): print("HOLE pt ", x, " ", z, " lands y=", snappedf(r.position.y, 0.01), " ", r.collider.get_path())
			z += st
		x += st
	print("HOLE scanned ", n, " suspicious ", voids.size())
	# only holes with ground on at least 3 of 4 sides (drops the world edge)
	var cells := {}
	for v in voids:
		var gi := Vector2i(int(round(v.x / st)), int(round(v.z / st))); var nb := 0
		for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]: if okset.has(gi + d) or okset.has(gi + d * 2): nb += 1
		if nb < 3: continue
		var k := Vector2i(int(floor(v.x / 4.0)), int(floor(v.z / 4.0))); cells[k] = cells.get(k, 0) + 1
	var out := []
	for k in cells: out.append([k.x * 4, k.y * 4, cells[k]])
	out.sort()
	for o in out: print("HOLE cell x=", o[0], " z=", o[1], " n=", o[2])
	quit()
