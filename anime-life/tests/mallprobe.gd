extends SceneTree
# v12 vs v11: load time, tris, meshes, materials, AABB
func _initialize():
	for nm in ["mall_v11_detail", "mall_v11_light", "mall_v12_detail", "mall_v12_light"]:
		var t0 := Time.get_ticks_usec()
		var ps = load("res://assets/models/mall/" + nm + ".glb")
		var t1 := Time.get_ticks_usec()
		var n: Node3D = ps.instantiate()
		root.add_child(n)
		var tris := 0; var meshes := 0; var surfs := 0
		var box := AABB()
		var first := true
		var mats := {}
		for g in n.find_children("*", "MeshInstance3D", true, false):
			var mi := g as MeshInstance3D
			if mi.mesh == null: continue
			meshes += 1
			for si in mi.mesh.get_surface_count():
				surfs += 1
				var arr = mi.mesh.surface_get_arrays(si)
				var idx = arr[Mesh.ARRAY_INDEX]
				var vtx = arr[Mesh.ARRAY_VERTEX]
				tris += (idx.size() / 3) if idx != null else (vtx.size() / 3)
				var m = mi.mesh.surface_get_material(si)
				if m != null: mats[String(m.resource_name)] = true
			var bb: AABB = mi.get_aabb()
			if first: box = bb; first = false
			else: box = box.merge(bb)
		print("MP %s load %.0f ms tris %d meshes %d surfs %d mats %d aabb %s" % [nm, (t1 - t0) / 1000.0, tris, meshes, surfs, mats.size(), str(box)])
		n.queue_free()
	quit()
