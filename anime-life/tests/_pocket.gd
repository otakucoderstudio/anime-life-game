# HOW HIGH IS THE POCKET THE LEAF SLIDES INTO? The leaf slides 0.85 m along its local +x. Rays are dropped from
# y 3.0 straight down over the slid leaf's own span, at the leaf's own plane, and the first hit above 1.5 m is the
# pocket's head. If the raised leaf (top 2.1999) is taller than that, it will clip while sliding.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var ff = m.get("far_field")
	var rec: Array = []
	for r in ff.get("et_leaf"):
		if (r[1] as Array).size() > 0: rec = r; break
	if rec.is_empty(): print("POCKET no leaf record"); quit(); return
	var b0: Transform3D = (rec[1] as Array)[0]
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var slide := float(ff.get("ET_LEAF_SLIDE"))
	print("POCKET leaf shut org (%.4f, %.4f, %.4f)  slide %.2f" % [b0.origin.x, b0.origin.y, b0.origin.z, slide])
	var lowest := 99.0
	for dx in [0.10, 0.30, 0.50, 0.70, 0.82]:
		for dz in [-0.03, 0.03]:
			var p: Vector3 = b0 * Vector3(slide + dx, 0.0, dz)
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 3.0, p.z), Vector3(p.x, 0.0, p.z))
			q.collide_with_areas = false
			var r := sp.intersect_ray(q)
			var y := -1.0
			var nm := "nothing"
			if not r.is_empty():
				y = (r.position as Vector3).y
				nm = String((r.collider as Node).name)
			if y > 1.5 and y < lowest: lowest = y
			print("POCKET dx %.2f dz %+.2f  from (%.4f, %.4f)  -> %s at y %.4f" % [dx, dz, p.x, p.z, nm, y])
	print("POCKET lowest head above the slid leaf: %.4f" % lowest)
	quit()
