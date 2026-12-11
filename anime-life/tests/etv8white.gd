extends SceneTree
var m: Node
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	var mi: MeshInstance3D = m.interior.find_children("*et_house_1_int*", "MeshInstance3D", true, false)[0]
	var am: ArrayMesh = mi.mesh
	var arr := am.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var white := 0; var brown := 0; var other := 0
	var floorwhite := 0; var floorall := 0
	for i in verts.size():
		var c := cols[i]
		if c.r > 0.9 and c.g > 0.9 and c.b > 0.9: white += 1
		elif c.r > 0.3 and c.r < 0.75 and c.g < c.r and c.b < c.g: brown += 1
		else: other += 1
		if abs(verts[i].y - 3.3800) < 0.01 or abs(verts[i].y - 0.2600) < 0.01:
			floorall += 1
			if c.r > 0.9 and c.g > 0.9 and c.b > 0.9: floorwhite += 1
	print("WHITE %d verts: %d near-white, %d brown, %d other | at floor heights %d of %d near-white" % [verts.size(), white, brown, other, floorwhite, floorall])
	print("WHITE done")
	quit()
