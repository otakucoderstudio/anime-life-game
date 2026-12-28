# IS THERE A GAP ABOVE THE SHUT LEAF? In leaf_shut.png the outside is still visible from the leaf's top edge up to
# the door head. Either a transom is meant to be there, or the leaf is shorter than the opening. The number that
# decides: the opening's height against the leaf's own height and where it sits.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 40: await process_frame
	var ff = m.get("far_field")
	var rec: Array = []
	for r in ff.get("et_leaf"):
		if (r[1] as Array).size() > 0: rec = r; break
	var bases: Array = rec[1]
	var b: Transform3D = bases[0]
	var la: AABB = (rec[0] as MultiMesh).mesh.get_aabb()
	print("TRANSOM leaf mesh AABB y %.4f..%.4f (height %.4f), base origin y %.4f, door centre x %.4f z %.4f" % [la.position.y, la.end.y, la.size.y, b.origin.y, b.origin.x, b.origin.z])
	print("TRANSOM aperture head %.4f  sill %.4f  clear %.4f" % [float(ff.get("ET_APERTURE_HEAD")), float(ff.get("ET_SILL_Y")), float(ff.get("ET_APERTURE_HEAD")) - float(ff.get("ET_SILL_Y"))])
	var leaf_top: float = b.origin.y + la.end.y
	print("TRANSOM leaf top y %.4f, door head y %.4f, gap above the leaf %.4f m" % [leaf_top, float(ff.get("ET_APERTURE_HEAD")), float(ff.get("ET_APERTURE_HEAD")) - leaf_top])
	# and does that gap see outside? a ray from inside, at the gap's height, through the door
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for y in [leaf_top + 0.02, (leaf_top + float(ff.get("ET_APERTURE_HEAD"))) * 0.5, float(ff.get("ET_APERTURE_HEAD")) - 0.02]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(b.origin.x, y, b.origin.z - 2.0), Vector3(b.origin.x, y, b.origin.z + 3.0))
		q.collide_with_areas = false
		var r: Dictionary = sp.intersect_ray(q)
		print("TRANSOM ray at y %.4f from inside outward -> %s" % [y, "NOTHING (sees outside)" if r.is_empty() else "%s at z %.4f" % [String((r.collider as Node).name), (r.position as Vector3).z]])
	quit()
