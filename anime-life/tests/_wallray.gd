# WHAT IS THE SURFACE, AND HOW FAR? One ray from the room's own inside camera toward -x at 1.60 m, and one from
# outside toward +x at the same height, printing the collider's name and the distance to it. A single flat colour is
# not proof of a wall; a body with a distance is.
extends SceneTree
func _initialize() -> void:
	var want := OS.get_environment("KIT")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == want and dr.is_empty(): dr = d
	if dr.is_empty(): print("WALLRAY %s -> no such door" % want); quit(); return
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 8: await process_frame
	var room: Node3D = m.get("interior") as Node3D
	if room == null: print("WALLRAY %s -> no interior" % want); quit(); return
	var org: Vector3 = room.global_position
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var inside := Vector3(org.x - 1.54, 1.60, org.z - 1.10)
	var outside := Vector3(org.x - 4.60, 1.60, org.z - 1.10)
	for pair in [["inside -x", inside, Vector3(-1, 0, 0)], ["outside +x", outside, Vector3(1, 0, 0)]]:
		var from: Vector3 = pair[1]
		var dir: Vector3 = pair[2]
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 10.0)
		q.collide_with_areas = false
		var r := sp.intersect_ray(q)
		if r.is_empty():
			print("WALLRAY %-20s %-11s from (%.2f, %.2f, %.2f) -> NOTHING within 10 m" % [want, pair[0], from.x, from.y, from.z])
		else:
			var hp: Vector3 = r.position
			print("WALLRAY %-20s %-11s from (%.2f, %.2f, %.2f) -> %s at x %.3f  dist %.4f" % [want, pair[0], from.x, from.y, from.z, String((r.collider as Node).name), hp.x, from.distance_to(hp)])
	print("WALLRAY %s room org (%.2f, %.2f, %.2f)  room aabb org (%.3f, %.3f, %.3f)" % [want, org.x, org.y, org.z,
		(room as Node3D).global_transform.origin.x, (room as Node3D).global_transform.origin.y, (room as Node3D).global_transform.origin.z])
	quit()
