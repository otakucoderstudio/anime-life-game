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
	# PLACED ABOVE THE APRON, NOT INSIDE IT. The frontage apron's top is 0.35 and the first version teleported the player to
	# y 0.10, so the body started embedded in the apron it was supposed to be standing on. He is dropped from 0.55 and
	# allowed to settle before the walk starts.
	p.teleport(b.origin - out * 1.6 + Vector3(0, 0.55, 0))
	for f: int in 20: await process_frame
	print("ETLEAF   settled at y %.4f before the walk (apron top 0.35, ground -0.05)" % p.global_position.y)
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
	# WHAT IS UNDER HIS FEET, AND WHAT IS IN FRONT OF THEM. The stop distance alone does not say whether the block is
	# the apron's edge, the sill or the wall: one ray down and one ray forward name it.
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 2.0, 0), p.global_position + Vector3(0, -2.0, 0))
	down.exclude = [p.get_rid()]
	var dh: Dictionary = sp.intersect_ray(down)
	var fwd := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.6, 0), b.origin + Vector3(0, 0.6, 0))
	fwd.exclude = [p.get_rid()]
	var fh: Dictionary = sp.intersect_ray(fwd)
	print("ETLEAF   feet on %s at y %.4f | forward hits %s at y %.4f | door y %.4f | player y %.4f" % [
		(str(dh.get("collider", null)) if not dh.is_empty() else "NOTHING"), float(dh.get("position", Vector3.ZERO).y) if not dh.is_empty() else -99.0,
		(str(fh.get("collider", null)) if not fh.is_empty() else "NOTHING"), float(fh.get("position", Vector3.ZERO).y) if not fh.is_empty() else -99.0,
		b.origin.y, p.global_position.y])
	# WHAT BLOCKS HIM, AT EVERY HEIGHT. One forward ray at one height is not a measurement of a doorway: the single ray at
	# 0.6 m found nothing, which says the blocker is elsewhere, not that there is none.
	for h in [0.3, 0.6, 1.2, 1.8]:
		var from: Vector3 = p.global_position + Vector3(0, h, 0)
		var to: Vector3 = b.origin + Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = [p.get_rid()]
		var hit: Dictionary = sp.intersect_ray(q)
		if hit.is_empty():
			print("ETLEAF     ray +%.1f m: NOTHING over %.3f m" % [h, from.distance_to(to)])
		else:
			print("ETLEAF     ray +%.1f m: %s at %.3f m, y %.3f" % [h, str(hit.get("collider", null)), from.distance_to(hit.get("position", from)), float(hit.get("position", Vector3.ZERO).y)])
	# VERTICAL RAYS AT THE STOP POINT. The horizontal ray at +0.3 m reported a hit at y 0.500 from a start of 0.8010, which a
	# horizontal ray cannot do - so the height of the surface in front of him is measured straight up and straight down here,
	# at his own position, and that answer cannot be geometrically impossible.
	for dy in [2.0, -1.0]:
		var vf: Vector3 = p.global_position + Vector3(0, 0.02, 0)
		var vt: Vector3 = vf + Vector3(0, dy, 0)
		var vq := PhysicsRayQueryParameters3D.create(vf, vt)
		vq.exclude = [p.get_rid()]
		var vh: Dictionary = sp.intersect_ray(vq)
		if vh.is_empty():
			print("ETLEAF     vertical %+.1f m from feet: NOTHING" % dy)
		else:
			print("ETLEAF     vertical %+.1f m from feet: %s at y %.4f (%.3f m)" % [dy, str(vh.get("collider", null)), float(vh.get("position", Vector3.ZERO).y), vf.distance_to(vh.get("position", vf))])
	print("ETLEAF     door centre %.4f,%.4f,%.4f | player %.4f,%.4f,%.4f | gap %.4f m" % [
		b.origin.x, b.origin.y, b.origin.z, p.global_position.x, p.global_position.y, p.global_position.z,
		Vector2(b.origin.x - p.global_position.x, b.origin.z - p.global_position.z).length()])
	# WHAT IS AT THE BACK OF THE REVEAL. He is inside the reveal, 0.2752 m short of its inner end at z -99.962, and the
	# capsule radius is 0.3 - so "he stopped 0.6 m into a 0.9 m reveal" is arithmetic that explains the number without
	# measuring anything. One ray along the reveal's axis decides it: a surface at the inner end makes the doorway a blind
	# recess, and no doorway geometry opens a blind recess; a miss says the capsule is what stopped him, not the geometry.
	for dy in [0.10, 0.30, 0.60, 1.00, 1.40]:
		var rf: Vector3 = p.global_position + Vector3(0, dy, 0)
		var rt: Vector3 = rf + Vector3(0, 0, -3.0)
		var rq := PhysicsRayQueryParameters3D.create(rf, rt)
		rq.exclude = [p.get_rid()]
		var rh: Dictionary = sp.intersect_ray(rq)
		if rh.is_empty():
			print("ETLEAF     into the reveal -z from y %.4f: NOTHING over 3.0 m" % rf.y)
		else:
			print("ETLEAF     into the reveal -z from y %.4f: %s at %.4f m, z %.4f" % [rf.y, str(rh.get("collider", null)), rf.distance_to(rh.get("position", rf)), float(rh.get("position", Vector3.ZERO).z)])
	# THE BOX ITSELF, NOT A RAY. A ray says "something"; the shape's own size and top say whether the thing in front of him
	# is a wall or a step. Every box in the body he is standing on, with the ones near his stop point first.
	var bd: Node = null
	for nd in m.find_children("*", "StaticBody3D", true, false):
		if String((nd as Node).get_path()) == "/root/Main/FarField/@StaticBody3D@2192": bd = nd
	if bd != null:
		var near: Array = []
		for ch in bd.get_children():
			if not (ch is CollisionShape3D): continue
			var cs3 := ch as CollisionShape3D
			if not (cs3.shape is BoxShape3D): continue
			var bs3 := cs3.shape as BoxShape3D
			var aabb: AABB = cs3.global_transform * AABB(-bs3.size * 0.5, bs3.size)
			var d2: float = Vector2(aabb.get_center().x - p.global_position.x, aabb.get_center().z - p.global_position.z).length()
			near.append([d2, aabb])
		near.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
		for n2 in near.slice(0, 4):
			var ab2: AABB = n2[1]
			print("ETLEAF     box %.2f m away: x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f" % [float(n2[0]),
				ab2.position.x, ab2.end.x, ab2.position.y, ab2.end.y, ab2.position.z, ab2.end.z])
	else:
		print("ETLEAF     body not found by path")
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
