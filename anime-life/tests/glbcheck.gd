extends SceneTree
func _tri(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D:
		var m: Mesh = (n as MeshInstance3D).mesh
		if m != null:
			for s in range(m.get_surface_count()):
				var arr = m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null and idx.size() > 0: t += int(idx.size() / 3)
				else:
					var v = arr[Mesh.ARRAY_VERTEX]
					if v != null: t += int(v.size() / 3)
	for c in n.get_children(): t += _tri(c)
	return t
func _init():
	for p in ["res://assets/models/easttown/interiors/et_house_1_int.glb", "res://assets/models/easttown/et_house_4_green_bungalow_cut.glb"]:
		var ps = load(p)
		if ps == null:
			print("GLBCHECK FAIL load returned null for ", p); continue
		var inst = ps.instantiate()
		print("GLBCHECK %-40s triangles %d" % [String(p).get_file(), _tri(inst)])
		inst.free()
	quit(0)
