# THE STOP POINT AT EYE HEIGHT. The first stop-point frame was taken from y 0.350 - below the room's floor at 0.500 -
# so it looked at the underside of the tiles. Same camera line, same yaw, 2 m back along the travel direction, 1.60 m.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var doors: Array = m.get("doors"); var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 6: await process_frame
	var fwd := Vector3(0.37, 0.0, -0.93).normalized()
	var stop := Vector3(270.543, 0.0, -100.272)
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(stop.x - fwd.x * 0.8, 1.60, stop.z - fwd.z * 0.8)
	cam.rotation = Vector3(0.0, -0.3736, 0.0)
	for i: int in 10: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/stoppoint_eye2.png")
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, stop + fwd * 3.0)
	q.collide_with_areas = false
	var r := sp.intersect_ray(q)
	if r.is_empty(): print("STOPEYE cam (%.3f, 1.600, %.3f) yaw -0.3736 -> nothing along the travel line" % [cam.global_position.x, cam.global_position.z])
	else: print("STOPEYE cam (%.3f, 1.600, %.3f) yaw -0.3736 -> %s at (%.3f, %.3f, %.3f) dist %.3f" % [cam.global_position.x, cam.global_position.z, String((r.collider as Node).name), r.position.x, r.position.y, r.position.z, cam.global_position.distance_to(r.position)])
	quit()
