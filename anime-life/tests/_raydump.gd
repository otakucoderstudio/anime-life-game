extends SceneTree
# World-space vertices for every triangle in the room, for ray casting outside the engine, plus the shell's transform.
var m: Node
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	var pl = m.player
	var org: Vector3 = m.interior.global_position
	pl.teleport(org + Vector3(0.0, 0.34, 1.6)); pl.yaw = 0.0; pl.pitch = deg_to_rad(-4.0)
	for i in 30: await physics_frame
	for i in 10: await process_frame
	var cam: Camera3D = root.get_camera_3d()
	var ct := cam.global_transform
	var head := {"cam_origin": [ct.origin.x, ct.origin.y, ct.origin.z],
		"cam_fwd": [-ct.basis.z.x, -ct.basis.z.y, -ct.basis.z.z],
		"cam_basis": [ct.basis.x.x, ct.basis.x.y, ct.basis.x.z, ct.basis.y.x, ct.basis.y.y, ct.basis.y.z, ct.basis.z.x, ct.basis.z.y, ct.basis.z.z],
		"cam_size": [get_root().size.x, get_root().size.y], "cam_fov": cam.fov, "cam_near": cam.near, "cam_far": cam.far,
		"nodes": {}, "tris": []}
	for n in _all(m.interior):
		if n is MeshInstance3D and n.mesh:
			var mi := n as MeshInstance3D
			var gt := mi.global_transform
			var mats: Array = []
			for si in mi.mesh.get_surface_count():
				var mat = mi.mesh.surface_get_material(si)
				var nm := "?"
				if mat != null:
					nm = str(mat.resource_name)
					if nm == "": nm = str(mat.resource_path).get_file()
				mats.append(nm)
			head["nodes"][str(mi.name)] = {"origin": [gt.origin.x, gt.origin.y, gt.origin.z],
				"basis": [gt.basis.x.x, gt.basis.x.y, gt.basis.x.z, gt.basis.y.x, gt.basis.y.y, gt.basis.y.z, gt.basis.z.x, gt.basis.z.y, gt.basis.z.z],
				"scale": [gt.basis.get_scale().x, gt.basis.get_scale().y, gt.basis.get_scale().z], "mats": mats}
			for si in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(si)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns := PackedVector3Array()
				if arr[Mesh.ARRAY_NORMAL] != null: ns = arr[Mesh.ARRAY_NORMAL]
				var idx = arr[Mesh.ARRAY_INDEX]
				var ni: int = (idx.size() if idx != null and idx.size() > 0 else 0)
				var nt: int = (ni if ni > 0 else vs.size()) / 3
				var nb := gt.basis.inverse().transposed()
				for t in range(nt):
					var i0: int = idx[t*3] if ni > 0 else t*3
					var i1: int = idx[t*3+1] if ni > 0 else t*3+1
					var i2: int = idx[t*3+2] if ni > 0 else t*3+2
					var a: Vector3 = gt * vs[i0]; var b: Vector3 = gt * vs[i1]; var c: Vector3 = gt * vs[i2]
					var wn := Vector3.ZERO
					if ns.size() > 0: wn = (nb * ns[i0]).normalized()
					head["tris"].append({"mi": str(mi.name), "surf": si, "tri": t,
						"v": [a.x,a.y,a.z,b.x,b.y,b.z,c.x,c.y,c.z],
						"n": [wn.x, wn.y, wn.z]})
	var f := FileAccess.open("/tmp/rd_h1.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(head)); f.close()
	print("DUMPED %d tris; nodes %s" % [head["tris"].size(), str(head["nodes"].keys())])
	print("SHELL xf %s" % str(head["nodes"].get("et_house_1_sand_shed_v2", {})))
	quit()
func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children(): out.append_array(_all(c))
	return out
