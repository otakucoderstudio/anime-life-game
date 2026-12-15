extends SceneTree
func _initialize() -> void:
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_file("res://assets/models/towers/tower_g_20m_v1_4.glb", st)
	var sc: Node3D = doc.generate_scene(st)
	print("MESHPROBE root children %d" % sc.get_child_count())
	for n in sc.get_children():
		print("MESHPROBE node %s xf %s" % [n.name, str((n as Node3D).transform if n is Node3D else Transform3D())])
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D)
		if m.mesh == null: continue
		print("MESHPROBE mesh %s surfaces %d xf %s aabb %s" % [m.name, m.mesh.get_surface_count(), str(m.transform), str(m.get_aabb())])
	# the geometry in the door span, by height band: is the 0.50 a plinth in front of the opening?
	var door_x := 0.0; var door_z := -4.05
	var bands := {}
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D)
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(s)
			for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var w: Vector3 = m.transform * v
				if absf(w.x - door_x) < 0.50 and w.z < door_z + 0.70 and w.z > door_z - 0.30:
					var b := int(floor(w.y * 10.0))
					bands[b] = int(bands.get(b, 0)) + 1
	var ks := bands.keys(); ks.sort()
	var out := ""
	for k in ks: out += "y%.1f:%d " % [float(k) / 10.0, int(bands[k])]
	print("MESHPROBE door-span vertices by height: %s" % out)
	# capsule from the shipping player scene
	var ps: PackedScene = load("res://player/player.tscn")
	if ps != null:
		var pn = ps.instantiate()
		for c in pn.find_children("*", "CollisionShape3D", true, false):
			var cs := (c as CollisionShape3D)
			if cs.shape is CapsuleShape3D:
				var cap := cs.shape as CapsuleShape3D
				print("MESHPROBE player capsule radius %.4f height %.4f node %s offset %s" % [cap.radius, cap.height, cs.name, str(cs.position)])
		pn.free()
	quit()
