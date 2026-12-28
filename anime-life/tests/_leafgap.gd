# IS THE GAP ABOVE THE LEAF ONE DOOR OR EVERY DOOR? The leaf's base transform is built at local y 0.0, a constant,
# while the sill it should sit above is per kit. This prints, for every east town leaf record, the base y, the mesh's
# own bottom and top, the head it has to reach, and the gap - then casts the rays on a leaf from another kit.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 40: await process_frame
	var ff = m.get("far_field")
	var head: float = float(ff.get("ET_APERTURE_HEAD"))
	var sill: float = float(ff.get("ET_SILL_Y"))
	print("LEAFGAP aperture head %.4f sill %.4f clear %.4f" % [head, sill, head - sill])
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var n := 0
	for rec in ff.get("et_leaf"):
		var bases: Array = rec[1]
		if bases.size() == 0: continue
		var la: AABB = (rec[0] as MultiMesh).mesh.get_aabb()
		var b: Transform3D = bases[0]
		n += 1
		print("LEAFGAP record %d: base y %.4f, mesh y %.4f..%.4f, leaf top %.4f, gap to head %.4f" % [n, b.origin.y, la.position.y, la.end.y, b.origin.y + la.end.y, head - (b.origin.y + la.end.y)])
		if n == 1:
			for y in [1.98, 2.08, 2.18, 0.60, 2.25]:
				var q := PhysicsRayQueryParameters3D.create(Vector3(b.origin.x, y, b.origin.z - 2.0), Vector3(b.origin.x, y, b.origin.z + 3.0))
				q.collide_with_areas = false
				var r: Dictionary = sp.intersect_ray(q)
				print("LEAFGAP   ray y %.4f -> %s" % [y, "NOTHING" if r.is_empty() else "%s at z %.4f" % [String((r.collider as Node).name), (r.position as Vector3).z]])
	quit()
