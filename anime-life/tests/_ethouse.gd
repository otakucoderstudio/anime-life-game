# WHAT DRAWS AN ENTERABLE EAST TOWN HOUSE. Not a MeshInstance3D in the lane band and not one of the lane multimeshes, so this
# asks every geometry instance in the scene whose world AABB crosses the box around house 4 (x 250..270, y 0..8, z -104..-88)
# and prints its class, its parent chain and its AABB.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var box := AABB(Vector3(250.0, 0.0, -104.0), Vector3(20.0, 8.0, 16.0))
	var n := 0
	for gi in m.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		var ab: AABB
		if g is MultiMeshInstance3D:
			# THE MESH AABB IS NOT WHERE THE INSTANCES ARE. A MultiMesh's own AABB sits at the mesh's origin; the instances
			# are placed by their own transforms, which is why a scene scan that reads the mesh AABB cannot see a street
			# full of houses. Each instance is tested by its origin here.
			var mm := (g as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null: continue
			var hits := 0
			for k in mm.instance_count:
				var w: Vector3 = g.global_transform * mm.get_instance_transform(k).origin
				if box.has_point(w): hits += 1
			if hits == 0: continue
			ab = g.global_transform * mm.mesh.get_aabb()
			var ch := String(g.name)
			var pa: Node = g.get_parent()
			while pa != null and pa != root:
				ch = String(pa.name) + "/" + ch
				pa = pa.get_parent()
			print("ETHOUSE   (multimesh %d instances, %d inside the box) %s  mesh y %.2f..%.2f size %.2f x %.2f x %.2f" % [mm.instance_count, hits, ch, mm.mesh.get_aabb().position.y, mm.mesh.get_aabb().end.y, mm.mesh.get_aabb().size.x, mm.mesh.get_aabb().size.y, mm.mesh.get_aabb().size.z])
		elif g is MeshInstance3D:
			var mm2 := (g as MeshInstance3D).mesh
			if mm2 == null: continue
			ab = g.global_transform * mm2.get_aabb()
		else:
			ab = g.global_transform * g.get_aabb()
		if not ab.intersects(box): continue
		var chain := String(g.name)
		var par: Node = g.get_parent()
		while par != null and par != root:
			chain = String(par.name) + "/" + chain
			par = par.get_parent()
		print("ETHOUSE %-22s %-52s aabb x %.1f..%.1f y %.2f..%.2f z %.1f..%.1f" % [g.get_class(), chain, ab.position.x, ab.end.x, ab.position.y, ab.end.y, ab.position.z, ab.end.z])
		n += 1
	print("ETHOUSE %d geometry instances cross the house-4 box" % n)
	quit(0)
