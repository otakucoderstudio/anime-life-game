# POSITIVE CONTROL FOR THE COLLIDER/RAY FIX. Before: a ray at eye height from the kit-1 room centre along
# (0.707, 0, 0.707) travelled 12 m with no hit, while the body stopped on the north wall. After: the same ray hits.
extends SceneTree
const PR := preload("res://world/probe_ray.gd")
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var ff = m.get("far_field")
	var dr: Dictionary = {}
	for d in ff.get("et_enter_doors"):
		var dd := d as Dictionary
		if String(dd.get("kind", "")) == "et_house_1_int": dr = dd; break
	var p = m.player
	var rr: Array = dr.get("ret", [0,0,0]); var pp: Array = dr.get("p", [0,0,0])
	var ret := Vector3(float(rr[0]), 0.1, float(rr[2]))
	var door := Vector3(float(pp[0]), 0.0, float(pp[2]))
	var dv := Vector3(door.x - ret.x, 0.0, door.z - ret.z).normalized()
	p.teleport(ret); p.yaw = atan2(-dv.x, -dv.z)
	for i: int in 12: await process_frame
	Input.action_press("ui_up")
	var f := 0
	while f < 200 and m.get("interior") == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 8: await process_frame
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	# THE SAME PATH THE BODY WALKED: x 273.5, facing +z, from the empty start the body used.
	cam.global_position = Vector3(273.50, 1.93, -100.00)
	cam.rotation = Vector3(0, PI, 0)
	for i: int in 10: await process_frame
	print("HCHECK renders=%s  %s" % [str(PR.renders(cam)), PR.report_line(cam, Vector2.ZERO)])
	var space: PhysicsDirectSpaceState3D = (root as Viewport).world_3d.direct_space_state
	# SAME LINE, THREE HEIGHTS: the capsule spans 0.50..2.02, so a ray at 1.93 and a body are not the same probe.
	for yy in [1.20, 1.60, 1.93, 2.10]:
		cam.global_position = Vector3(273.50, yy, -100.00)
		cam.rotation = Vector3(0, PI, 0)
		for i: int in 3: await process_frame
		var hit: Dictionary = PR.cast(cam, Vector2.ZERO, space, 14.0)
		if hit.is_empty():
			print("HCHECK ray y %.2f  MISS" % yy)
		else:
			print("HCHECK ray y %.2f  HIT '%s' at (%.3f, %.3f, %.3f) normal (%.2f, %.2f, %.2f)" % [yy, String(hit.collider.name), hit.position.x, hit.position.y, hit.position.z, hit.normal.x, hit.normal.y, hit.normal.z])
	# the body, from an empty point by the north wall
	p.teleport(Vector3(273.50, 0.60, -100.00)); p.yaw = PI; p.pitch = 0.0
	for i: int in 25: await process_frame
	Input.action_press("ui_up")
	for k in 40:
		await physics_frame
	Input.action_release("ui_up")
	for i: int in 6: await process_frame
	var names: Array = []
	for ci in p.get_slide_collision_count():
		var c: KinematicCollision3D = p.get_slide_collision(ci)
		if c != null and c.get_collider() != null: names.append(String((c.get_collider() as Node).name))
	print("HCHECK BODY end (%.3f, %.3f, %.3f) colliders %s" % [p.global_position.x, p.global_position.y, p.global_position.z, str(names)])
	quit()
