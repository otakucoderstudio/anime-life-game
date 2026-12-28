# IS THERE A BODY IN THE DOOR LEAF, AND DOES IT FOLLOW THE LEAF? The leaf is a MultiMesh instance slid by an
# instance transform; a collider that does not follow it would be either always shut or always open.
# Rays are fired at the leaf's shut place and its slid place, first with the player far away and then near.
# RAYS FIRE AT HANDLE HEIGHT, leaf origin y + 1.0 m. The first version of this probe fired at y 0, which is the
# ground: it hit GroundBody at its own start point in all four cases and answered nothing about the leaf. If you
# change the height, say so here.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var ff = m.get("far_field")
	var p = m.player
	var rec: Array = []
	for r in ff.get("et_leaf"):
		if (r[1] as Array).size() > 0: rec = r; break
	if rec.is_empty(): print("LEAFSHUT no east town leaf record"); quit(); return
	var bases: Array = rec[1]
	var b0: Transform3D = bases[0]
	print("LEAFSHUT leaf 0 shut at (%.4f, %.4f, %.4f)  slide %.2f  instances %d" % [b0.origin.x, b0.origin.y, b0.origin.z, float(ff.get("ET_LEAF_SLIDE")), bases.size()])
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var shut := b0.origin
	var slid := b0.origin + b0.basis * Vector3(0.85, 0, 0)
	# 1 far away: the leaf must be shut and must have a body
	p.teleport(shut + Vector3(0, 0.1, 12.0))
	for i: int in 40: await process_frame
	var r1 := _ray(sp, shut, Vector3(0, 0.9, 0))
	print("LEAFSHUT far: ray at the shut place -> %s" % _hit(r1))
	var r1b := _ray(sp, slid, Vector3(0, 0.9, 0))
	print("LEAFSHUT far: ray at the slid place -> %s" % _hit(r1b))
	# 2 near: the leaf slides away, so the shut place must open and the slid place must close
	p.teleport(shut + Vector3(0, 0.1, 1.2))
	for i: int in 40: await process_frame
	var r2 := _ray(sp, shut, Vector3(0, 0.9, 0))
	print("LEAFSHUT near: ray at the shut place -> %s" % _hit(r2))
	var r2b := _ray(sp, slid, Vector3(0, 0.9, 0))
	print("LEAFSHUT near: ray at the slid place -> %s" % _hit(r2b))
	quit()
func _ray(sp: PhysicsDirectSpaceState3D, at: Vector3, off: Vector3) -> Dictionary:
	# THE RAY WAS AT y 0, WHICH IS THE GROUND. It hit GroundBody at its own start point in all four cases and said
	# nothing about the leaf. A door is tested at handle height.
	var y := at.y + 1.0
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, y, at.z + 1.2), Vector3(at.x, y, at.z - 1.2))
	q.collide_with_areas = false
	return sp.intersect_ray(q)
func _hit(r: Dictionary) -> String:
	if r.is_empty(): return "nothing"
	var c: Node = r.collider
	return "%s at z %.4f" % [String(c.name), (r.position as Vector3).z]
