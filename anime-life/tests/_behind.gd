# WHAT IS BEHIND THE SHELL IN THE MIDDLE? The frame changes there when the shell's mesh is hidden, so this names the
# bodies the rays meet in that region and, by hiding candidates one at a time, which mesh draws it.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var ff = m.get("far_field")
	var dr: Dictionary = {}
	for d in ff.get("et_enter_doors"):
		var dd := d as Dictionary
		if String(dd.get("kind", "")) == "et_house_1_int": dr = dd; break
	var p = m.player
	var pp: Array = dr.get("p", [0,0,0])
	var door := Vector3(float(pp[0]), 0.1, float(pp[2]))
	p.teleport(Vector3(door.x, 0.1, door.z + 5.0)); p.yaw = 0.0
	for i: int in 10: await process_frame
	Input.action_press("ui_up")
	var f := 0
	while f < 150 and m.get("interior") == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 6: await process_frame
	var shell: Node3D = null
	for n in m.find_children("et_house_1_*_v2", "Node3D", true, false):
		if String((n as Node3D).name).contains("_col"): continue
		shell = n as Node3D; break
	if shell != null: shell.visible = false
	var room: Node3D = m.get("interior") as Node3D
	var ro: Vector3 = room.global_position
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(ro.x, 1.60, ro.z)
	cam.rotation = Vector3(0, 0, 0)
	for i: int in 8: await process_frame
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for pt in [Vector2(900, 300), Vector2(1100, 400), Vector2(1000, 500), Vector2(1200, 250)]:
		var d: Vector3 = cam.project_ray_normal(pt)
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + d * 40.0)
		q.collide_with_areas = false
		var r := sp.intersect_ray(q)
		if r.is_empty(): print("BEHIND %s -> nothing within 40 m" % str(pt)); continue
		var hp: Vector3 = r.position
		print("BEHIND %-14s -> %s at (%.3f, %.3f, %.3f) dist %.3f normal (%.2f, %.2f, %.2f)" % [str(pt), String((r.collider as Node).name), hp.x, hp.y, hp.z, cam.global_position.distance_to(hp), r.normal.x, r.normal.y, r.normal.z])
	quit()
