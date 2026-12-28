# THE FOUR POINTS, on the kit-0 lot at org (271.5, 0, -101.5) yaw PI.
# 1 a ray from the street must stop at the shell wall; 2 a ray from inside must stop at the room's wall;
# 3 the doorway must pass a ray at y 0.90 to z -100.10 or deeper; 4 the player must stand, floor 0.5000.
extends SceneTree
var m: Node
func _aabb(cs: CollisionShape3D) -> Array:
	var sh := cs.shape
	var lo := Vector3(1e9,1e9,1e9); var hi := Vector3(-1e9,-1e9,-1e9)
	if sh is BoxShape3D:
		var h := (sh as BoxShape3D).size * 0.5; var b := cs.global_transform.basis
		for sx in [-1.0,1.0]:
			for sy in [-1.0,1.0]:
				for sz in [-1.0,1.0]:
					var w: Vector3 = cs.global_position + b.x*(h.x*sx) + b.y*(h.y*sy) + b.z*(h.z*sz)
					lo = lo.min(w); hi = hi.max(w)
	elif sh is ConcavePolygonShape3D:
		for v in (sh as ConcavePolygonShape3D).get_faces():
			var w: Vector3 = cs.global_transform * v
			lo = lo.min(w); hi = hi.max(w)
	return [lo, hi]
func _ray(from: Vector3, to: Vector3) -> Array:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	var r: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty(): return [false, to, ""]
	return [true, r.position, str(r.collider.name) + "/" + str(r.collider.shape_owner_get_owner(0).name if false else "")]
func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	print("WALLS4 door centre world x %.4f z %.4f" % [269.96, -99.086])
	# NOT BY NODE NAME. The auto-generated name @StaticBody3D@2192 is an ordinal that moves when anything else in the
	# scene changes, and looking for it found nothing on this build. Pick the body that actually owns the most shapes
	# in this lot's footprint, which is the thing the question is about.
	var body: Node = null
	var best := 0
	for n in m.find_children("*", "StaticBody3D", true, false):
		var c := 0
		for ch in n.get_children():
			if not (ch is CollisionShape3D) or (ch as CollisionShape3D).shape == null: continue
			var ab := _aabb(ch as CollisionShape3D)
			if (ab[0] as Vector3).x > (ab[1] as Vector3).x: continue
			if (ab[0] as Vector3).x > 267.0 and (ab[1] as Vector3).x < 276.0 and (ab[0] as Vector3).z > -106.0 and (ab[1] as Vector3).z < -98.0: c += 1
		if c > best: best = c; body = n
	if body == null: print("WALLS4 no body holds shapes in this lot"); quit(); return
	print("WALLS4 picked %s with %d shapes in the lot" % [str(body.get_path()), best])
	print("WALLS4 body %s, %d shape children" % [str(body.get_path()), body.get_child_count()])
	var n := 0
	for c in body.get_children():
		if not (c is CollisionShape3D) or (c as CollisionShape3D).shape == null: continue
		var ab := _aabb(c as CollisionShape3D); var lo: Vector3 = ab[0]; var hi: Vector3 = ab[1]
		if lo.x > hi.x: continue   # the empty-AABB sentinel passes a box test, so it has to be rejected by hand
		if lo.x > 267.0 and hi.x < 276.0 and lo.z > -106.0 and hi.z < -98.0:
			n += 1
			print("WALLS4 shape %-2d %s x %8.4f..%8.4f  y %7.4f..%7.4f  z %9.4f..%9.4f" % [n, (c as CollisionShape3D).shape.get_class(), lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
	print("WALLS4 %d shapes in this lot" % n)
	# 1 the shell wall from the street: at x 269.96, from z -97.0 toward the house, at chest height above the door head
	for y in [0.90, 1.40, 3.00]:
		var r1 := _ray(Vector3(269.96, y, -97.0), Vector3(269.96, y, -104.0))
		print("WALLS4 P1 street ray y %.2f: hit %s at z %.4f" % [y, str(r1[0]), (r1[1] as Vector3).z])
	# 3 the doorway: the same ray at 0.90 must reach z -100.10 or deeper
	var r3 := _ray(Vector3(269.96, 0.90, -97.0), Vector3(269.96, 0.90, -104.0))
	print("WALLS4 P3 doorway at y 0.90 reaches z %.4f  %s" % [(r3[1] as Vector3).z, "PASS" if (r3[1] as Vector3).z <= -100.10 else "BLOCKED"])
	# 2 from inside the room outward, at three heights, four directions
	var ins := Vector3(269.96, 1.20, -102.50)
	for d in [Vector3(0,0,-1), Vector3(0,0,1), Vector3(-1,0,0), Vector3(1,0,0)]:
		var r2 := _ray(ins, ins + d * 6.0)
		print("WALLS4 P2 from inside dir %s: hit %s at %s" % [str(d), str(r2[0]), str(r2[1])])
	# 4 the player stands on the sill: drop a body at the door centre and read where it lands
	var p := CharacterBody3D.new(); var csx := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.268; cap.height = 1.70; csx.shape = cap; p.add_child(csx)
	root.add_child(p); p.global_position = Vector3(269.96, 1.60, -99.60)
	# A CharacterBody3D DOES NOT FALL ON ITS OWN. The first version of this probe read y 1.6000 after 120 frames and
	# that was the probe standing still, not the player standing up. Gravity is applied and move_and_slide is called,
	# which is the same pair the game's own player uses.
	for i in 180:
		p.velocity.y -= 9.8 * (1.0 / 60.0)
		p.move_and_slide()
		await physics_frame
	print("WALLS4 P4 stand at the doorway: y %.4f after 180 frames, moved from 1.6000 by %.4f  (floor 0.5000)" % [p.global_position.y, 1.6000 - p.global_position.y])
	# and walk into the room: three metres of forward input, does the body end up inside
	var start_z := p.global_position.z
	for i in 180:
		p.velocity.y -= 9.8 * (1.0 / 60.0)
		p.velocity.z = -1.6
		p.move_and_slide()
		await physics_frame
	print("WALLS4 P4 walk in: z %.4f -> %.4f, y %.4f" % [start_z, p.global_position.z, p.global_position.y])
	quit()
