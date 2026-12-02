extends SceneTree
func _aabb(n: Node, xf: Transform3D, out: Array):
	if n is MeshInstance3D and n.mesh != null:
		var t: Transform3D = xf * n.transform
		out.append([n.name, t * n.mesh.get_aabb()])
	for c in n.get_children():
		if c is Node3D: _aabb(c, xf * (n.transform if n is Node3D and n != null else Transform3D.IDENTITY), out)
func _initialize():
	for nm in ["rail_level_crossing_20", "rail_track_20_v2", "rail_ramp_25", "rail_tunnel_20_v2"]:
		var ps = load("res://assets/models/rail/" + nm + ".glb") if ResourceLoader.exists("res://assets/models/rail/" + nm + ".glb") else null
		if ps == null: print("XA missing ", nm); continue
		var n: Node3D = ps.instantiate()
		var out := []
		for c in n.get_children():
			if c is Node3D: _aabb(c, Transform3D.IDENTITY, out)
		if n is MeshInstance3D: out.append([n.name, n.mesh.get_aabb()])
		for o in out: print("XA ", nm, " ", o[0], " pos=", o[1].position, " size=", o[1].size)
	quit()
