extends SceneTree
# Hotaru's pool decal numbers against the geometry that exists. Reads the collision boxes for the counter and the tables,
# which are the shapes the game actually walks against, and the mesh for the counter's top surface and front face.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/poolcheck.gd
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	var room: Node3D = m.interior
	var org: Vector3 = room.global_position
	print("--- collision boxes with a top between 0.90 and 1.15 m ---")
	for n in room.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if not (cs.shape is BoxShape3D): continue
		var b: Vector3 = (cs.shape as BoxShape3D).size
		var box: AABB = cs.global_transform * AABB(-b * 0.5, b)
		var c: Vector3 = box.get_center() - org
		var top: float = c.y + b.y * 0.5
		if top > 0.90 and top < 1.15:
			print("box ", String(cs.get_parent().name), " x ", "%.2f" % (c.x - b.x * 0.5), "..", "%.2f" % (c.x + b.x * 0.5),
				" z ", "%.2f" % (c.z - b.z * 0.5), "..", "%.2f" % (c.z + b.z * 0.5), " top ", "%.3f" % top)
	print("--- collision boxes with a top between 0.70 and 0.80 m (table tops) ---")
	for n in room.find_children("*", "CollisionShape3D", true, false):
		var cs2 := n as CollisionShape3D
		if not (cs2.shape is BoxShape3D): continue
		var b2: Vector3 = (cs2.shape as BoxShape3D).size
		var box2: AABB = cs2.global_transform * AABB(-b2 * 0.5, b2)
		var c2: Vector3 = box2.get_center() - org
		var top2: float = c2.y + b2.y * 0.5
		if top2 > 0.70 and top2 < 0.80 and b2.x > 0.6 and b2.z > 0.6:
			print("table ", String(cs2.get_parent().name), " centre x=", "%.2f" % c2.x, " z=", "%.2f" % c2.z,
				" size ", "%.2f" % b2.x, " x ", "%.2f" % b2.z, " top ", "%.3f" % top2)
	# the counter's own top surface and front face, from the mesh
	var shell: MeshInstance3D = null
	for n in room.find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name).contains("interior_"): shell = n
	var arr := shell.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var top_y := 0.0
	var top_box := AABB(Vector3(1e9, 1e9, 1e9), Vector3.ZERO)
	var front_z := 99.0
	var i := 0
	while i + 2 < idx.size():
		var a := verts[idx[i]]; var b := verts[idx[i + 1]]; var c := verts[idx[i + 2]]
		var nrm := (b - a).cross(c - a).normalized()
		var ctr := (a + b + c) / 3.0
		# the counter top: up-facing, in the counter height band, and in the counter's x span
		if nrm.y > 0.8 and ctr.y > 0.95 and ctr.y < 1.12 and ctr.x > -3.1 and ctr.x < 2.0 and ctr.z > 1.4 and ctr.z < 2.6:
			for v in [a, b, c]: top_box = top_box.expand(v)
			top_y = maxf(top_y, ctr.y)
		# the face a customer stands at: vertical, in the counter footprint, facing -z
		elif absf(nrm.y) < 0.3 and nrm.z < -0.7 and ctr.y > 0.20 and ctr.y < 0.90 and ctr.x > -3.1 and ctr.x < 2.0 and ctr.z > 1.4 and ctr.z < 2.6:
			front_z = minf(front_z, ctr.z)
		i += 3
	print("--- counter from the mesh ---")
	print("top surface x ", "%.2f" % top_box.position.x, "..", "%.2f" % top_box.end.x,
		"  z ", "%.2f" % top_box.position.z, "..", "%.2f" % top_box.end.z, "  y ", "%.3f" % top_y)
	print("customer-side face z=", "%.3f" % front_z)
	quit()
