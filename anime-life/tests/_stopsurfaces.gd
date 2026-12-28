# WHAT ARE THE TWO SURFACES IN THE STOP-POINT FRAME? Same camera, same yaw, eye height. Rays are cast through the
# screen points that hold the pale sloped surface with the green triangle (bottom left) and the wooden surface in
# the middle, and each hit names its body, its position, its face normal, and the mesh instance it belongs to.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 6: await process_frame
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	var fwd := Vector3(0.37, 0.0, -0.93).normalized()
	var stop := Vector3(270.543, 0.0, -100.272)
	cam.global_position = Vector3(stop.x - fwd.x * 0.8, 1.60, stop.z - fwd.z * 0.8)
	cam.rotation = Vector3(0.0, -0.3736, 0.0)
	for i: int in 8: await process_frame
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var pts := {"pale surface (380, 700)": Vector2(380, 700), "pale surface (450, 800)": Vector2(450, 800),
		"green triangle (380, 585)": Vector2(380, 585), "wood middle (900, 560)": Vector2(900, 560),
		"wood middle (1050, 600)": Vector2(1050, 600), "wood edge (760, 545)": Vector2(760, 545)}
	for k in pts:
		var d: Vector3 = cam.project_ray_normal(pts[k])
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + d * 12.0)
		q.collide_with_areas = false
		var r := sp.intersect_ray(q)
		if r.is_empty(): print("STOPSURF %-26s -> nothing" % k); continue
		var hp: Vector3 = r.position
		var nn: Vector3 = r.normal
		print("STOPSURF %-26s -> %s at (%.3f, %.3f, %.3f) dist %.3f  normal (%.2f, %.2f, %.2f)" % [k, String((r.collider as Node).name), hp.x, hp.y, hp.z, cam.global_position.distance_to(hp), nn.x, nn.y, nn.z])
	quit()
