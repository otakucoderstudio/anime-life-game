extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var ff = null
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	var st = m.get_world_3d().direct_space_state
	var keys := ["et:0","et:1","et:2","et:3","et:4","et:5","ot:0","ot:1","ot:2","ot:3","ot:4","ot:5"]
	for key in keys:
		var xf: Transform3D = Transform3D()
		var found := false
		for ck in ff.house_xf:
			if ff.house_xf[ck].has(key) and ff.house_xf[ck][key].size() > 0:
				xf = ff.house_xf[ck][key][0][0]; found = true; break
		if not found:
			print("BOX %s no lot" % key); continue
		var o := xf.origin
		var fwd: Vector3 = xf.basis * Vector3(0, 0, -1)
		var side: Vector3 = xf.basis * Vector3(1, 0, 0)
		var out := ""
		for hy in [1.0, 0.45]:
			var a := o + fwd * 6.0 + Vector3(0, hy, 0)
			var b := o + Vector3(0, hy, 0)
			var q := PhysicsRayQueryParameters3D.create(a, b)
			var h: Dictionary = st.intersect_ray(q)
			if h.is_empty(): out += " front@%.2f=none" % hy
			else: out += " front@%.2f=%.4f" % [hy, (h["position"] - o).dot(fwd)]
		var a2 := o + side * 6.0 + Vector3(0, 1.0, 0)
		var q2 := PhysicsRayQueryParameters3D.create(a2, o + Vector3(0, 1.0, 0))
		var h2: Dictionary = st.intersect_ray(q2)
		if h2.is_empty(): out += " side=none"
		else: out += " side=%.4f" % [(h2["position"] - o).dot(side)]
		print("BOX %s origin=(%.2f,%.2f) yaw=%.1f%s" % [key, o.x, o.z, rad_to_deg(xf.basis.get_euler().y), out])
	quit(0)
