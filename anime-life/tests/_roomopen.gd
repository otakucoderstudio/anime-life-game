# WHICH SIDE OF THE KIT-0 ROOM IS OPEN? Eight horizontal rays at eye height from the recorded inside camera, out to
# 8 m. A side with nothing in it is a side the player can see the outdoors through. The shell and the room are both
# present in the scene; this says whether either one closes each side.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var doors: Array = m.get("doors"); var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 6: await process_frame
	var cam := Vector3(269.96, 0.6, -102.6)
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var names := ["+x", "-x", "+z", "-z", "+x+z", "+x-z", "-x+z", "-x-z"]
	var dirs := [Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,0,1), Vector3(0,0,-1),
		Vector3(1,0,1).normalized(), Vector3(1,0,-1).normalized(), Vector3(-1,0,1).normalized(), Vector3(-1,0,-1).normalized()]
	for i in dirs.size():
		var q := PhysicsRayQueryParameters3D.create(cam, cam + (dirs[i] as Vector3) * 8.0)
		q.collide_with_areas = false
		var r := sp.intersect_ray(q)
		if r.is_empty():
			print("ROOMOPEN %-5s -> NOTHING within 8 m" % names[i])
		else:
			var hp: Vector3 = r.position
			print("ROOMOPEN %-5s -> %s at (%.3f, %.3f, %.3f) dist %.3f" % [names[i], String((r.collider as Node).name), hp.x, hp.y, hp.z, cam.distance_to(hp)])
	quit()
