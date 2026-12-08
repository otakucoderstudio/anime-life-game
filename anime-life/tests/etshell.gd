extends SceneTree
# WHY THE ROOM IS NOT AROUND HIM. Prints the shell node the room built, its AABB, how many mesh instances it holds and
# whether the walls are there in collision, so "no walls in the picture" is answered by the room and not by the camera.
var m: Node

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 25: await physics_frame
	var it = m.interior
	var org: Vector3 = it.global_position
	print("SHELL kind %s raw %s, bb %s .. %s" % [str(it.kind), str(it.get("raw")), str(it._bb.position), str(it._bb.end)])
	var sp: Dictionary = m.interior_specs["et_house_1_int"]
	print("SHELL spec keys %s" % str(sp.keys()))
	print("SHELL spec shell_glb '%s' exists %s" % [str(sp.get("shell_glb", "")), str(ResourceLoader.exists(String(sp.get("shell_glb", "")))) if sp.has("shell_glb") else "-"])
	print("SHELL outer_shell %s" % str(it.get("outer_shell")))
	var sh = it.get("shell")
	print("SHELL shell node %s children %d" % [str(sh), sh.get_child_count() if sh != null else -1])
	var meshes := 0; var aabb := AABB()
	var first := true
	if sh != null:
		var stack: Array = [sh]
		while stack.size() > 0:
			var n = stack.pop_back()
			for c in n.get_children(): stack.append(c)
			if n is MeshInstance3D:
				meshes += 1
				var a: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
				aabb = a if first else aabb.merge(a); first = false
	print("SHELL mesh instances %d, merged aabb %s .. %s, visible %s" % [meshes, str(aabb.position - org), str(aabb.end - org), str(sh.visible) if sh != null else "-"])
	var os = it.get("outer_shell")
	if os != null:
		var mi: Array = os.find_children("*", "MeshInstance3D", true, false)
		print("SHELL outer meshes %d" % mi.size())
		for m2 in mi:
			var mm := m2 as MeshInstance3D
			print("   mesh %s visible %s layers %d aabb %s .. %s" % [String(mm.name), str(mm.visible), mm.layers, str((mm.global_transform * mm.get_aabb()).position - org), str((mm.global_transform * mm.get_aabb()).end - org)])
	var st: PhysicsDirectSpaceState3D = it.get_world_3d().direct_space_state
	for d in [Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,0,1), Vector3(0,0,-1)]:
		var q := PhysicsRayQueryParameters3D.create(org + Vector3(2.36225, 1.55, -3.55), org + Vector3(2.36225, 1.55, -3.55) + d * 8.0)
		var hit: Dictionary = st.intersect_ray(q)
		print("SHELL wall ray %s -> %s" % [str(d), ("hit at %s" % str(hit.position - org)) if not hit.is_empty() else "nothing"])
	quit()
