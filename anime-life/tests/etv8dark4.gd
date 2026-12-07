extends SceneTree
var m: Node
var org: Vector3
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	org = m.interior.global_position
	var cam := Camera3D.new(); root.add_child(cam); cam.near = 0.05; cam.far = 200.0; cam.fov = 70.0
	cam.global_position = org + Vector3(1.85, 4.98, 2.20)
	cam.look_at(org + Vector3(1.85, 2.20, -0.60), Vector3.UP)
	cam.make_current()
	for i in 6: await process_frame
	var p := Vector2(300, 490)
	var o := cam.project_ray_origin(p); var d := cam.project_ray_normal(p)
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 60.0)
	var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
	print("DARK4 hit %s face_index %d local (%.4f, %.4f, %.4f) normal %s" % [str((hit.collider as Node).name), hit.face_index, hit.position.x - org.x, hit.position.y - org.y, hit.position.z - org.z, str(hit.normal)])
	var mi: MeshInstance3D = m.interior.find_children("*et_house_1_int*", "MeshInstance3D", true, false)[0]
	var am: ArrayMesh = mi.mesh
	var total := 0
	for s in am.get_surface_count():
		var arr0 := am.surface_get_arrays(s)
		var idx0: PackedInt32Array = arr0[Mesh.ARRAY_INDEX]
		var cnt := idx0.size() / 3
		var mat0: Material = am.surface_get_material(s)
		if mat0 is StandardMaterial3D:
			print("DARK4 surface %d: %d tri, material %s albedo %s" % [s, cnt, (mat0 as StandardMaterial3D).resource_name, str((mat0 as StandardMaterial3D).albedo_color)])
		else:
			print("DARK4 surface %d: %d tri, material %s" % [s, cnt, str(mat0)])
		if hit.face_index >= total and hit.face_index < total + cnt:
			var arr := am.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var f: int = hit.face_index - total
			var a := verts[idx[f * 3]]; var b := verts[idx[f * 3 + 1]]; var c := verts[idx[f * 3 + 2]]
			var fn := (b - a).cross(c - a).normalized()
			var mat: Material = am.surface_get_material(s)
			var col := Color.WHITE
			var mname := "none"
			if mat is StandardMaterial3D:
				col = (mat as StandardMaterial3D).albedo_color
				mname = (mat as StandardMaterial3D).resource_name
			print("DARK4 surface %d tri %d in surface | a (%.4f, %.4f, %.4f) b (%.4f, %.4f, %.4f) c (%.4f, %.4f, %.4f)" % [s, f, a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z])
			print("DARK4 geometric normal %s | dot with view ray %.4f (negative means we see the back)" % [str(fn), fn.dot(d)])
			print("DARK4 material %s albedo %s" % [mname, str(col)])
		total += cnt
	print("DARK4 total tris counted %d" % total)
	print("DARK4 done")
	quit()
