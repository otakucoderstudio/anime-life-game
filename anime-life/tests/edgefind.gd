extends SceneTree
# Marches outward from the city along several lines and prints where ground ends (10 m of no ground).
func _ground(sp, x, z) -> bool:
	var r = sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 8.0, z), Vector3(x, -40.0, z)))
	return r != null and r.position.y >= -1.0 and r.position.y < 7.0
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var sp = m.get_world_3d().direct_space_state
	for dir in [Vector2(1,0), Vector2(-1,0), Vector2(0,1), Vector2(0,-1)]:
		var res := []
		for off in [-120.0, -60.0, 0.0, 60.0, 120.0]:
			var perp: Vector2 = Vector2(absf(dir.y), absf(dir.x)) * off
			var d := 0.0; var last := 0.0; var gap := 0.0
			while d < 800.0:
				var p: Vector2 = perp + dir * d
				if _ground(sp, p.x, p.y): last = d; gap = 0.0
				else:
					gap += 1.0
					if gap > 10.0: break
				d += 1.0
			res.append(snappedf(last, 1.0))
		print("EDGE dir ", dir, " last ground ", res)
	quit()
