# THE HOUSE MULTIMESHES' OWN TRANSFORMS. A contact quad per instance needs to know where the instance's base is: the
# transform origin, the mesh AABB's own y range, and how many instances are in the lane band.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var shown := 0
	for mi in m.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mi as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null: continue
		var n := mm.instance_count
		var ab: AABB = mm.mesh.get_aabb()
		var inband := 0
		var sample := ""
		for k in n:
			var t: Transform3D = mm.get_instance_transform(k)
			var w: Vector3 = mmi.global_transform * t.origin
			if w.x > 236.0 and w.x < 286.0 and w.z > -100.0 and w.z < -92.0:
				inband += 1
				if inband <= 2:
					sample += " (%.2f, %.3f, %.2f)" % [w.x, w.y, w.z]
		if inband == 0: continue
		print("ETMM %-26s instances %4d  in lane %3d  mesh aabb y %.3f..%.3f  size %.2f x %.2f x %.2f  sample%s" % [String(mmi.name), n, inband, ab.position.y, ab.end.y, ab.size.x, ab.size.y, ab.size.z, sample])
		shown += 1
	print("ETMM %d multimeshes carry instances in the lane band" % shown)
	quit(0)
