extends SceneTree
var m: Node
var org: Vector3
var cam: Camera3D
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	org = m.interior.global_position
	for c in m.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	cam = Camera3D.new(); root.add_child(cam); cam.near = 0.05; cam.far = 200.0; cam.fov = 70.0
	cam.global_position = org + Vector3(1.85, 4.98, 2.20)
	cam.look_at(org + Vector3(1.85, 2.20, -0.60), Vector3.UP)
	cam.make_current()
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/cap-A-original.png")
	print("CAP2 A saved")
	var mi: MeshInstance3D = m.interior.find_children("*et_house_1_int*", "MeshInstance3D", true, false)[0]
	var am: ArrayMesh = mi.mesh
	var arr := am.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var up := 0; var down := 0; var mixed := 0; var ny := {}
	var cap := PackedInt32Array()
	var rest := PackedInt32Array()
	for f in idx.size() / 3:
		var i0 := idx[f * 3]; var i1 := idx[f * 3 + 1]; var i2 := idx[f * 3 + 2]
		if abs(verts[i0].y - 4.3800) < 0.0005 and abs(verts[i1].y - 4.3800) < 0.0005 and abs(verts[i2].y - 4.3800) < 0.0005:
			var s := 0
			for i in [i0, i1, i2]:
				var sgn: int = 1 if norms[i].y > 0.5 else (-1 if norms[i].y < -0.5 else 0)
				if sgn > 0: up += 1
				elif sgn < 0: down += 1
				else: mixed += 1
				ny[snappedf(norms[i].y, 0.001)] = true
			cap.append_array([i0, i1, i2])
		else:
			rest.append_array([i0, i1, i2])
	print("CAP2 cap vertices: %d up, %d down, %d mixed | distinct normal.y %s" % [up, down, mixed, str(ny.keys())])
	if cols.size() == verts.size():
		var i0 := cap[0]
		print("CAP2 vertex colour at first cap vertex %s" % str(cols[i0]))
	var mat: Material = am.surface_get_material(0)
	if mat is StandardMaterial3D:
		var sm: StandardMaterial3D = mat
		print("CAP2 material %s | vcol_as_albedo %s | transparency %d | cull %d | albedo %s" % [sm.resource_name, str(sm.vertex_color_use_as_albedo), sm.transparency, sm.cull_mode, str(sm.albedo_color)])
	# rebuild: cap triangles in their own surface with an unshaded red material
	var restarr := []; restarr.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX: restarr[k] = arr[k]
	restarr[Mesh.ARRAY_INDEX] = rest
	var caparr := []; caparr.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX: caparr[k] = arr[k]
	caparr[Mesh.ARRAY_INDEX] = cap
	var nm := ArrayMesh.new()
	nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, restarr)
	nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, caparr)
	mi.mesh = nm
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color(1, 0.1, 0.1)
	mi.set_surface_override_material(1, red)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/cap-B-red.png")
	print("CAP2 B saved, cap in red")
	print("CAP2 done")
	quit()
