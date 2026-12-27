extends SceneTree
# DOES AN EAST TOWN DOOR BLOCK WHEN SHUT AND PASS WHEN OPEN? One door from each of three different kits.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_etleaf.gd
const FRAMES := 120
var m
var p

func _set_leaf(rec: Array, i: int, v: float) -> void:
	var b: Transform3D = rec[1][i]
	rec[2][i] = v
	var moved := Transform3D(b.basis, b.origin + b.basis * Vector3(0.85 * v, 0, 0))
	(rec[0] as MultiMesh).set_instance_transform(i, moved)
	((rec[3][i]) as CollisionShape3D).transform = moved * (rec[4] as Transform3D)

func _walk(tag: String, rec: Array, i: int, shut: bool) -> void:
	_set_leaf(rec, i, 0.0 if shut else 1.0)
	var b: Transform3D = rec[1][i]
	var house: Vector3 = rec[6][i]
	# PERPENDICULAR TO THE WALL, not the diagonal from the lot centre through the door: the door sits up to 2.05 m off
	# centre, so the first version walked into the wall BESIDE the opening and its stop proved nothing about the doorway.
	var out := b.basis.z.normalized()
	if out.dot(house - b.origin) > 0.0: out = -out
	p.teleport(b.origin - out * 1.6 + Vector3(0, 0.1, 0))
	for f: int in 8: await process_frame
	p.yaw = atan2(out.x, out.z)
	Input.action_press("ui_up")
	var far := 1e9
	var seen := ""
	var names := {}
	for f: int in FRAMES:
		await physics_frame
		far = minf(far, p.global_position.distance_to(b.origin))
		for k in p.get_slide_collision_count():
			var ck: KinematicCollision3D = p.get_slide_collision(k)
			var co: Object = ck.get_collider()
			if co is Node:
				var nm := String((co as Node).get_path())
				if names.size() < 2: names[nm] = true
				if nm.contains("ETLeafBodies") and seen == "":
					seen = "frame %d %s n(%.2f,%.2f,%.2f)" % [f, nm, ck.get_normal().x, ck.get_normal().y, ck.get_normal().z]
	Input.action_release("ui_up")
	print("ETLEAF %s kit %d idx %d %s: closest %.4f m, leaf contact %s, touched %s" % [
		tag, int(rec[5]), i, "SHUT" if shut else "OPEN", far, (seen if seen != "" else "NEVER"), str(names.keys())])

func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 10: await process_frame
	p = m.get("player")
	var ff = m.get("far_field")
	var recs: Array = ff.et_leaf
	print("ETLEAF %d leaf records, kits %s, instances %s" % [recs.size(),
		str(recs.map(func(r): return int(r[5]))), str(recs.map(func(r): return (r[1] as Array).size()))])
	var done := {}
	for rec in recs:
		var k := int(rec[5])
		if done.has(k) or k != 0: continue
		if (rec[1] as Array).is_empty(): continue
		done[k] = true
		await _walk("kit%d" % k, rec, 0, true)
		await _walk("kit%d" % k, rec, 0, false)
		if done.size() >= 1: break
	quit(0)
