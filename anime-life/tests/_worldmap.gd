extends SceneTree
# World-space map: camera transform + every interior triangle's world centroid, world normal and camera distance.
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
	for i in 6: await process_frame
	var cam: Camera3D = root.get_camera_3d()
	var ct := cam.global_transform
	var head := {"cam_origin": [ct.origin.x, ct.origin.y, ct.origin.z],
		"cam_fwd": [-ct.basis.z.x, -ct.basis.z.y, -ct.basis.z.z],
		"cam_up": [ct.basis.y.x, ct.basis.y.y, ct.basis.y.z],
		"cam_right": [ct.basis.x.x, ct.basis.x.y, ct.basis.x.z],
		"interior_origin": [m.interior.global_position.x, m.interior.global_position.y, m.interior.global_position.z],
		"interior_basis": [m.interior.global_transform.basis.x.x, m.interior.global_transform.basis.x.y, m.interior.global_transform.basis.x.z,
			m.interior.global_transform.basis.y.x, m.interior.global_transform.basis.y.y, m.interior.global_transform.basis.y.z,
			m.interior.global_transform.basis.z.x, m.interior.global_transform.basis.z.y, m.interior.global_transform.basis.z.z],
		"tris": []}
	var out: Array = []
	_collect(m.interior, cam, out)
	head["tris"] = out
	var f := FileAccess.open("/tmp/wm_h1.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(head)); f.close()
	print("DUMP %d tris  cam %s" % [out.size(), str(ct.origin)])
	quit()

func _collect(n: Node, cam: Camera3D, out: Array) -> void:
	if n is MeshInstance3D and n.mesh:
		var mi := n as MeshInstance3D
		var gt := mi.global_transform
		var nb := gt.basis.inverse().transposed()
		for si in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns := PackedVector3Array()
			if arr[Mesh.ARRAY_NORMAL] != null: ns = arr[Mesh.ARRAY_NORMAL]
			var idx = arr[Mesh.ARRAY_INDEX]
			var ni: int = (idx.size() if idx != null and idx.size() > 0 else 0)
			var nt: int = (ni if ni > 0 else vs.size()) / 3
			for t in range(nt):
				var i0: int = idx[t*3] if ni > 0 else t*3
				var i1: int = idx[t*3+1] if ni > 0 else t*3+1
				var i2: int = idx[t*3+2] if ni > 0 else t*3+2
				var wc: Vector3 = gt * ((vs[i0] + vs[i1] + vs[i2]) / 3.0)
				var wn := Vector3.ZERO
				if ns.size() > 0: wn = (nb * ((ns[i0] + ns[i1] + ns[i2]) / 3.0)).normalized()
				var sp: Vector2 = cam.unproject_position(wc)
				out.append({"mi": str(mi.name), "surf": si, "tri": t, "sx": sp.x, "sy": sp.y,
					"behind": cam.is_position_behind(wc), "dist": cam.global_position.distance_to(wc),
					"w": [wc.x, wc.y, wc.z], "wn": [wn.x, wn.y, wn.z],
					"mi_org": [gt.origin.x, gt.origin.y, gt.origin.z]})
	for ch in n.get_children():
		_collect(ch, cam, out)
