extends SceneTree
# the merged bellows must occupy exactly the same box as the four pieces did
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 10: await process_frame
	var t = m.get_node_or_null("Train")
	for g in t._bellows:
		var node: Node3D = g
		var kids := 0
		var box := AABB()
		var first := true
		var tris := 0
		for c in node.get_children():
			var mi := c as MeshInstance3D
			if mi == null: continue
			kids += 1
			var bb: AABB = mi.mesh.get_aabb()
			bb.position += mi.position
			box = bb if first else box.merge(bb)
			first = false
			for s in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(s)
				if arr.size() > 2 and arr[Mesh.ARRAY_INDEX] != null: tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				elif arr.size() > 0 and arr[Mesh.ARRAY_VERTEX] != null: tris += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		print("BB %s meshes=%d tris=%d box pos=(%.3f,%.3f,%.3f) size=(%.3f,%.3f,%.3f)" % [String(node.name), kids, tris, box.position.x, box.position.y, box.position.z, box.size.x, box.size.y, box.size.z])
	quit()
