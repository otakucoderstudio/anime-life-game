# WHAT EXACTLY IS AT z -99.9620? Iterate every collision shape under the body the ray reports, and print those whose
# world AABB contains a point just in front of that surface, at the door centre and at the sill's height plus 0.4.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var body: Node = null
	for n in m.find_children("*", "StaticBody3D", true, false):
		if str(n.name).begins_with("@StaticBody3D@2192"):
			body = n; break
	if body == null:
		print("BLOCKER body not found by that name")
		quit(); return
	print("BLOCKER body %s with %d shape children" % [str(body.get_path()), body.get_child_count()])
	var probes := [Vector3(269.96, 0.90, -99.30), Vector3(269.96, 1.40, -99.30), Vector3(269.96, 0.90, -99.98)]
	for pr in probes:
		var found := 0
		for c in body.get_children():
			if not (c is CollisionShape3D): continue
			var cs := c as CollisionShape3D
			if cs.shape == null: continue
			var aabb: AABB = cs.global_transform * cs.shape.get_debug_mesh().get_aabb() if false else AABB()
			var sh := cs.shape
			var lo := Vector3(1e9,1e9,1e9); var hi := Vector3(-1e9,-1e9,-1e9)
			if sh is BoxShape3D:
				# ALL EIGHT CORNERS. center minus each basis vector is a POINT, not an AABB, and for a rotated box it is
				# wrong - which is how the first version of this probe reported zero shapes containing a point the ray hit.
				var h := (sh as BoxShape3D).size * 0.5
				var b := cs.global_transform.basis
				for sx in [-1.0, 1.0]:
					for sy in [-1.0, 1.0]:
						for sz in [-1.0, 1.0]:
							var w: Vector3 = cs.global_position + b.x * (h.x * sx) + b.y * (h.y * sy) + b.z * (h.z * sz)
							lo = lo.min(w); hi = hi.max(w)
			elif sh is ConcavePolygonShape3D:
				var faces: PackedVector3Array = (sh as ConcavePolygonShape3D).get_faces()
				if faces.size() == 0: continue
				for v in faces:
					var w: Vector3 = cs.global_transform * v
					lo = lo.min(w); hi = hi.max(w)
			else:
				continue
			if pr.x >= lo.x - 1e-4 and pr.x <= hi.x + 1e-4 and pr.y >= lo.y - 1e-4 and pr.y <= hi.y + 1e-4 and pr.z >= lo.z - 1e-4 and pr.z <= hi.z + 1e-4:
				found += 1
				if found <= 6:
					print("BLOCKER probe %s contained by %s (%s) x %.4f..%.4f y %.4f..%.4f z %.4f..%.4f" % [str(pr), str(cs.name), sh.get_class(), lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
		print("BLOCKER probe %s: %d shape(s) contain it" % [str(pr), found])
	quit()
