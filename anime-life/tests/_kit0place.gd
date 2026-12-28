# WHERE DOES THE ROOM ACTUALLY GO? The lot's own record carries org and yaw, and the house box is placed with that
# rotation - so a room built with identity was built in the wrong frame. This reads the record, builds the room there,
# and answers main's four points against the box that contains the blocker point.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	var ff = m.get_node_or_null("FarField")
	var rec: Dictionary = {}
	for d in ff.et_enter_doors:
		if String(d.get("kind", "")) == "et_house_1_int":
			rec = d; break
	print("PLACE record for kit 0: ", rec)
	if rec.is_empty():
		print("PLACE no record"); quit(); return
	var org: Array = rec["org"]; var yaw: float = float(rec["yaw"])
	var spec: Dictionary = (m.interior_specs["et_house_1_int"] as Dictionary).duplicate()
	spec["shell_present"] = true
	spec["room_lift"] = 0.2400
	var it = load("res://world/interior.gd").new()
	m.add_child(it)
	it.position = Vector3(float(org[0]), 0.0, float(org[2]))
	it.rotation.y = yaw
	var ok: bool = it.build("et_house_1_int", spec, m.colliders)
	await process_frame
	var lo := Vector3(1e9,1e9,1e9); var hi := Vector3(-1e9,-1e9,-1e9)
	for node in it.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null: continue
		var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
		lo = lo.min(ab.position); hi = hi.max(ab.position + ab.size)
	print("PLACE build %s at org %s yaw %.4f -> room bounds x %.4f..%.4f y %.4f..%.4f z %.4f..%.4f" % [str(ok), str(it.position), yaw, lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
	# the box that contains the known blocker point
	var body: Node = null
	for n in m.find_children("*", "StaticBody3D", true, false):
		if str(n.name).begins_with("@StaticBody3D@2192"): body = n; break
	var target: CollisionShape3D = null
	var tlo := Vector3.ZERO; var thi := Vector3.ZERO
	for c in body.get_children():
		if not (c is CollisionShape3D): continue
		var cs := c as CollisionShape3D
		if not (cs.shape is BoxShape3D): continue
		var h := (cs.shape as BoxShape3D).size * 0.5
		var b := cs.global_transform.basis
		var l := Vector3(1e9,1e9,1e9); var u := Vector3(-1e9,-1e9,-1e9)
		for sx in [-1.0,1.0]:
			for sy in [-1.0,1.0]:
				for sz in [-1.0,1.0]:
					var w: Vector3 = cs.global_position + b.x*(h.x*sx) + b.y*(h.y*sy) + b.z*(h.z*sz)
					l = l.min(w); u = u.max(w)
		if Vector3(269.96, 0.9, -99.98).x >= l.x-1e-4 and Vector3(269.96,0.9,-99.98).x <= u.x+1e-4 and 0.9 >= l.y-1e-4 and 0.9 <= u.y+1e-4 and -99.98 >= l.z-1e-4 and -99.98 <= u.z+1e-4:
			target = cs; tlo = l; thi = u; break
	if target == null:
		print("PLACE no box contains the blocker point"); quit(); return
	print("PLACE box %s x %.4f..%.4f y %.4f..%.4f z %.4f..%.4f" % [str(target.name), tlo.x, thi.x, tlo.y, thi.y, tlo.z, thi.z])
	var pts := {
		"room centre": Vector3((lo.x+hi.x)*0.5, 1.0, (lo.z+hi.z)*0.5),
		"room door inside": Vector3(269.96, 1.0, thi.z - 0.35),
		"room centre outside": Vector3((lo.x+hi.x)*0.5, 1.0, thi.z + 0.35),
		"street by the door": Vector3(269.96, 1.0, -98.60),
	}
	var sp2: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for k in pts:
		var p: Vector3 = pts[k]
		var f := Vector3(p.x, 2.0, p.z)
		var h: Dictionary = sp2.intersect_ray(PhysicsRayQueryParameters3D.create(f, f + Vector3(0, -2.0, 0)))
		print("PLACE floor under %-22s %s" % [k, ("y %.4f (%s)" % [float(h.get("position", Vector3.ZERO).y), str(h.get("collider", null))]) if not h.is_empty() else "NOTHING"])
		var inside := p.x >= tlo.x-1e-4 and p.x <= thi.x+1e-4 and p.y >= tlo.y-1e-4 and p.y <= thi.y+1e-4 and p.z >= tlo.z-1e-4 and p.z <= thi.z+1e-4
		print("PLACE point %-22s %s  inside box: %s" % [k, str(p), str(inside)])
	quit()
