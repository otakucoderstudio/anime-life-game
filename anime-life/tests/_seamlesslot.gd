# ONE LOT BUILT IN PLACE: does the gate pass, is the building solid, and is the doorway the only way in?
# Builds the district only (no far field, no player) and answers with physics queries, so it runs in seconds.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_seamlesslot.gd
extends SceneTree

const LOT := "G2"
const CAP_R := 0.2679
const CAP_H := 1.5179

func _cap() -> CapsuleShape3D:
	var c := CapsuleShape3D.new(); c.radius = CAP_R; c.height = CAP_H; return c

func _cast(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3, dist: float) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _cap(); q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = dir.normalized() * dist
	var r := space.cast_motion(q)
	if r.is_empty(): return -1.0
	return float(r[0]) * dist   # safe fraction * distance: how far the capsule can travel before it touches

func _initialize() -> void:
	var d = load("res://world/district.gd").new()
	root.add_child(d)
	d.build()
	for i: int in 10: await physics_frame
	var space := root.get_viewport().world_3d.direct_space_state
	var inst = d.get_node_or_null("ShellInstaller")
	if inst == null: print("SEAMLESSLOT no ShellInstaller"); quit(1); return
	var trig := {}
	for dr in d.shell_doors:
		if String(dr.get("lot", "")) == LOT: trig = dr; break
	if trig.is_empty(): print("SEAMLESSLOT lot %s has no trigger" % LOT); quit(2); return
	var p := Vector3(float(trig.p[0]), 0.0, float(trig.p[2]))
	var ret := Vector3(float(trig.ret[0]), 0.0, float(trig.ret[2]))
	var outward: Vector3 = (ret - p).normalized()
	var tang := Vector3(outward.z, 0, -outward.x)
	print("SEAMLESSLOT trigger p=(%.3f, %.3f) ret=(%.3f, %.3f) outward=(%.2f, %.2f) seamless=%s org=%s" % [p.x, p.z, ret.x, ret.z, outward.x, outward.z, str(trig.get("seamless", false)), str(trig.get("org", []))])
	var walls: Node = d.get_node_or_null("Lots/LotWalls_%s" % LOT)
	var leafbody: Node = d.get_node_or_null("Lots/Leaf_%s/LeafBody_%s" % [LOT, LOT])
	print("SEAMLESSLOT bodies: lot walls %s, leaf body %s" % [("yes" if walls != null else "NO"), ("yes" if leafbody != null else "NO")])
	# THE CAPSULE STANDS ON THE FLOOR. h 1.5179 is the whole capsule, so a body standing on y 0 has its centre at 0.7589;
	# centred at 0.35 its feet are 0.41 m under the floor and the doorway's sill stops it whatever the leaf does.
	var stand: float = CAP_H * 0.5
	var start: Vector3 = p + outward * 1.6; start.y = stand
	# 1. the doorway, leaf CLOSED: the capsule must be stopped at the leaf
	d.leaf_slide(LOT, false)
	for i: int in 20: await process_frame
	var closed_d := _cast(space, start, -outward, 3.0)
	# 2. the wall 1.00 m beside the door: stopped by the building's own wall
	var wall_from: Vector3 = start + tang * 1.0
	var wall_d := _cast(space, wall_from, -outward, 3.0)
	# the floor at the doorway, so a stop at the sill can be told from a stop at a wall
	var dq := PhysicsRayQueryParameters3D.create(Vector3(p.x, 3.0, p.z), Vector3(p.x, -1.0, p.z))
	var dh := space.intersect_ray(dq)
	print("SEAMLESSLOT floor at the doorway: %s" % ("none" if dh.is_empty() else "y %.4f on %s" % [(dh["position"] as Vector3).y, str((dh["collider"] as Node).name)]))
	# 3. the doorway, leaf OPEN: the capsule must get through, past the door plane and into the room
	d.leaf_slide(LOT, true)
	for i: int in 20: await process_frame
	var open_d := _cast(space, start, -outward, 3.0)
	print("SEAMLESSLOT cast closed-leaf %.3f m | wall+1.00 %.3f m | open-leaf %.3f m (of 3.0 each)" % [closed_d, wall_d, open_d])
	var ok := closed_d >= 0.0 and closed_d < 1.45 and wall_d >= 0.0 and wall_d < 1.45 and open_d >= 2.0
	print("SEAMLESSLOT %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)
