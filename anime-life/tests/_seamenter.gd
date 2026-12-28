# WALK INTO A HOUSE THAT IS NOT HOUSE 1. Calls _enter_seamless with a real door record for each East Town kind and
# prints where the room landed and what its floor is, so "it builds" is a number and not a hope.
extends SceneTree
var m: Node
func _floor_at(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 3.0, p.z), Vector3(p.x, p.y - 3.0, p.z))
	q.collide_with_areas = false
	var r: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	return (r.position as Vector3).y if not r.is_empty() else -99.0
func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	var doors: Array = m.get("doors")
	var seen: Dictionary = {}
	for dr in doors:
		var k := String(dr.get("kind", ""))
		if not k.begins_with("et_house_") or seen.has(k): continue
		seen[k] = true
		m.call("_enter_seamless", dr)
		for i in 10: await process_frame
		var it = m.get("interior")
		if it == null:
			print("SEAMENTER %-18s NO ROOM BUILT" % k); continue
		var org := Vector3(float(dr.org[0]), 0.0, float(dr.org[2]))
		print("SEAMENTE%s room at %s  record org %s yaw %.4f  children %d  floor at centre y %.4f" % [
			k, str((it as Node3D).global_position), str(org), float(dr.yaw), (it as Node).get_child_count(),
			_floor_at(org + Vector3(0, 0, 0))])
		m.call("exit_interior")
		for i in 10: await process_frame
	quit()
