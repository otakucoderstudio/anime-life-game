extends SceneTree
# Loads car GLBs (env FILES, comma list of absolute paths or res://) and prints nodes, positions, tri counts and the whole AABB.
func _tris(n: Node) -> int:
	var t := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null: continue
		for s in m.get_surface_count():
			var a = m.surface_get_arrays(s); var ix = a[Mesh.ARRAY_INDEX]; t += (ix.size() if ix != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return t
func _own(c: Node) -> int:
	if not (c is MeshInstance3D) or (c as MeshInstance3D).mesh == null: return 0
	var t := 0; var m := (c as MeshInstance3D).mesh
	for s in m.get_surface_count():
		var a = m.surface_get_arrays(s); var ix = a[Mesh.ARRAY_INDEX]; t += (ix.size() if ix != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return t
func _initialize():
	for f in OS.get_environment("FILES").split(","):
		var root_n: Node
		if f.begins_with("res://"): root_n = (load(f) as PackedScene).instantiate()
		else:
			var doc := GLTFDocument.new(); var st := GLTFState.new()
			if doc.append_from_file(f, st) != OK: print("CARLOAD FAIL ", f); continue
			root_n = doc.generate_scene(st)
		root.add_child(root_n)
		var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
		for mi in root_n.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (mi as Node3D).global_transform * (mi as MeshInstance3D).get_aabb(); lo = lo.min(a.position); hi = hi.max(a.end)
		for mi in root_n.find_children("*", "MeshInstance3D", true, false):
			var ga: AABB = (mi as Node3D).global_transform * (mi as MeshInstance3D).get_aabb()
			print("CARG ", mi.name, " y ", snappedf(ga.position.y, 0.001), "..", snappedf(ga.end.y, 0.001), " z ", snappedf(ga.position.z, 0.001), "..", snappedf(ga.end.z, 0.001))
		print("CARLOAD ", f.get_file(), " tris=", _tris(root_n), " aabb min=", lo, " max=", hi, " size=", hi - lo)
		for c in root_n.find_children("*", "Node3D", true, false):
			print("CARNODE ", f.get_file(), " ", root_n.get_path_to(c), " cls=", c.get_class(), " pos=", (c as Node3D).position, " rot=", (c as Node3D).rotation_degrees, " tris=", _own(c), " aabb=", ((c as MeshInstance3D).get_aabb() if c is MeshInstance3D else ""))
		for ap in root_n.find_children("*", "AnimationPlayer", true, false):
			print("CARANIM ", f.get_file(), " ", (ap as AnimationPlayer).get_animation_list())
	quit()
