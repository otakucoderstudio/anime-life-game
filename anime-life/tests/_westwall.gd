extends SceneTree
# Does this house have its own west wall? Camera inside the room facing -x, then hide the exterior shell and re-shoot.
var m: Node
func _initialize():
	var h := OS.get_environment("HOUSE"); if h == "": h = "et_house_2_int"
	var ext := OS.get_environment("EXT")
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter(h, Vector3(0, 0, -40))
	for i in 90: await process_frame
	var pl = m.player
	var org: Vector3 = m.interior.global_position
	pl.teleport(org + Vector3(0.6, 0.34, 1.6)); pl.yaw = deg_to_rad(90.0); pl.pitch = 0.0
	for i in 30: await physics_frame
	for i in 10: await process_frame
	var names: Array = []
	for n in _all(m.interior):
		if n is MeshInstance3D: names.append(str(n.name))
	print("MESHES IN INTERIOR: %s" % str(names))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/al_%s_westwall.png" % h)
	print("SAVED al_%s_westwall" % h)
	var cam: Camera3D = root.get_camera_3d()
	var out: Array = []
	_collect(m.interior, cam, out)
	var f := FileAccess.open("/tmp/st_%s.json" % h, FileAccess.WRITE)
	f.store_string(JSON.stringify(out)); f.close()
	print("DUMP %d tris" % out.size())
	var hit := 0
	if ext != "":
		for n in _all(m.interior):
			if n is MeshInstance3D and str(n.name).begins_with(ext):
				n.visible = false; hit += 1
	print("hid %d under [%s]" % [hit, ext])
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/al_%s_westwall_noext.png" % h)
	print("SAVED noext")
	quit()

func _collect(n: Node, cam: Camera3D, out: Array) -> void:
	if n is MeshInstance3D and n.mesh:
		var mi := n as MeshInstance3D
		var gt := mi.global_transform
		for si in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var ni: int = (idx.size() if idx != null and idx.size() > 0 else 0)
			var nt: int = (ni if ni > 0 else vs.size()) / 3
			for t in range(nt):
				var i0: int = idx[t*3] if ni > 0 else t*3
				var i1: int = idx[t*3+1] if ni > 0 else t*3+1
				var i2: int = idx[t*3+2] if ni > 0 else t*3+2
				var lp: Vector3 = (vs[i0] + vs[i1] + vs[i2]) / 3.0
				var wp: Vector3 = gt * lp
				var sp: Vector2 = cam.unproject_position(wp)
				out.append({"mi": str(mi.name), "surf": si, "tri": t, "sx": sp.x, "sy": sp.y, "behind": cam.is_position_behind(wp), "dist": cam.global_position.distance_to(wp), "lp": [lp.x, lp.y, lp.z]})
	for ch in n.get_children():
		_collect(ch, cam, out)

func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children(): out.append_array(_all(c))
	return out
