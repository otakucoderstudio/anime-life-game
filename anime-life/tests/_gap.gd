# WHERE IS THE GAP THE SHELL WAS COVERING? Real path into kit 1, shell hidden, camera at the room centre looking down
# -z at eye height. A grid of rays over the frame records which ones find nothing at all - that region is the hole -
# and which body each hit ray meets, so the hole's edges are named rather than guessed.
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
	var sc: Node3D = m.find_child("et_house_1_sand_shed_v2_col", true, false) as Node3D
	if sc is StaticBody3D: (sc as StaticBody3D).collision_layer = 0
	print("GAP shell mesh hidden=%s  shell collider layer 0=%s" % [str(shell != null), str(sc is StaticBody3D)])
	var room: Node3D = m.get("interior") as Node3D
	var ro: Vector3 = room.global_position
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(ro.x, 1.60, ro.z)
	cam.rotation = Vector3(0, 0, 0)
	for i: int in 8: await process_frame
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var miss := 0; var tot := 0
	var minx := 9999; var maxx := -9999; var miny := 9999; var maxy := -9999
	var names := {}
	for iy in 24:
		for ix in 40:
			var sx := 40.0 + ix * 38.0
			var sy := 20.0 + iy * 36.0
			var d: Vector3 = cam.project_ray_normal(Vector2(sx, sy))
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + d * 30.0)
			q.collide_with_areas = false
			var r := sp.intersect_ray(q)
			tot += 1
			if r.is_empty():
				miss += 1
				minx = min(minx, sx); maxx = max(maxx, sx); miny = min(miny, sy); maxy = max(maxy, sy)
			else:
				var nm := String((r.collider as Node).name)
				names[nm] = int(names.get(nm, 0)) + 1
	print("GAP room org (%.2f, %.2f, %.2f)  cam (%.2f, 1.60, %.2f)  rays %d  misses %d" % [ro.x, ro.y, ro.z, cam.global_position.x, cam.global_position.z, tot, miss])
	if miss > 0:
		print("GAP miss box in screen px: x %.0f..%.0f  y %.0f..%.0f" % [minx, maxx, miny, maxy])
		# corners of the miss box, converted to world points on a plane 3 m out
		for c in [Vector2(minx, miny), Vector2(maxx, miny), Vector2(minx, maxy), Vector2(maxx, maxy)]:
			var dc: Vector3 = cam.project_ray_normal(c)
			var wp: Vector3 = cam.global_position + dc * 3.0
			print("GAP   corner %s -> world (%.3f, %.3f, %.3f)" % [str(c), wp.x, wp.y, wp.z])
	print("GAP hits: %s" % str(names))
	quit()
