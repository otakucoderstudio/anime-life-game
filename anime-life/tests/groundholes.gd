extends SceneTree
# Marwan: "the ground shows from underneath in places". Cast straight down on a grid over the whole walkable
# map and report every cell where nothing is hit, i.e. a hole the player can look through.
var m
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(20)
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var step := 2.0
	var x0 := -340.0; var x1 := 451.0; var z0 := -190.0; var z1 := 261.0
	var holes: Array = []
	var n := 0
	var x := x0
	while x <= x1:
		var z := z0
		while z <= z1:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60.0, z), Vector3(x, -40.0, z))
			q.collide_with_areas = false
			var hit: Dictionary = space.intersect_ray(q)
			n += 1
			if hit.is_empty(): holes.append([x, z])
			z += step
		x += step
	print("GH cast %d rays, %d holes" % [n, holes.size()])
	var rows := {}
	for h in holes:
		var key := int(h[1])
		if not rows.has(key): rows[key] = []
		rows[key].append(float(h[0]))
	var keys: Array = rows.keys(); keys.sort()
	var shown := 0
	for k in keys:
		if shown >= 40: break
		var xs: Array = rows[k]; xs.sort()
		var run_lo: float = xs[0]; var run_hi: float = xs[0]; var out: Array = []
		for i in range(1, xs.size()):
			if float(xs[i]) - run_hi <= step + 0.01: run_hi = float(xs[i])
			else:
				out.append("x %.0f..%.0f" % [run_lo, run_hi]); run_lo = float(xs[i]); run_hi = float(xs[i])
		out.append("x %.0f..%.0f" % [run_lo, run_hi])
		print("GH z=%d: %s" % [k, ", ".join(out)])
		shown += 1
	quit()
