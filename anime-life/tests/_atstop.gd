# WHAT IS AT (270.543, -100.272)? The angled walk stopped there, 1.18 m inside the door. A ray at chest height in
# the direction the player was walking names the thing instead of leaving it as "something".
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var doors: Array = m.get("doors")
	var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr)
	m.call("_enter_seamless", dr)
	for i: int in 10: await process_frame
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var from := Vector3(270.543, 1.20, -100.272)
	for d in [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-0.37, 0, -0.93)]:
		var q := PhysicsRayQueryParameters3D.create(from, from + (d as Vector3).normalized() * 1.5)
		q.collide_with_areas = false
		var r: Dictionary = sp.intersect_ray(q)
		if r.is_empty(): print("ATSTOP dir %s -> nothing within 1.5 m" % str(d))
		else: print("ATSTOP dir %s -> %s at (%.3f, %.3f, %.3f)" % [str(d), String((r.collider as Node).name), (r.position as Vector3).x, (r.position as Vector3).y, (r.position as Vector3).z])
	# and what the room has near that spot
	var it = m.get("interior")
	for c in (it as Node).find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var a: AABB = mi.global_transform * mi.get_aabb()
		if a.has_point(Vector3(270.543, 1.20, -100.272)): print("ATSTOP mesh %s contains the point, aabb y %.3f..%.3f" % [str(mi.name), a.position.y, a.end.y])
	quit()
