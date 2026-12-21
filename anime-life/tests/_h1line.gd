# WHAT IS THE BRIGHT VERTICAL LINE. Cast a ray through the pixels of the line from the same camera that shot the frame and
# report what each one hits: node, position, normal, and the surface it belongs to. A line nobody can name is not a frame
# for a person.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	var p = m.player
	var org: Vector3 = m.interior.global_position if m.interior != null else Vector3.ZERO
	p.teleport(org + Vector3(-2.45, 3.40, 1.70)); p.yaw = atan2(-1.0, 0.0)
	for i: int in 12: await process_frame
	var cam: Camera3D = null
	for c in p.find_children("*", "Camera3D", true, false): cam = c
	if cam == null: print("H1LINE no camera"); quit(1); return
	print("H1LINE camera at (%.3f, %.3f, %.3f)" % [cam.global_position.x, cam.global_position.y, cam.global_position.z])
	var space := cam.get_world_3d().direct_space_state
	for sx in [496.0, 500.0, 504.0, 508.0]:
		for sy in [220.0, 300.0, 380.0, 460.0, 520.0]:
			var vp := Vector2(sx, sy)
			var from := cam.project_ray_origin(vp)
			var nrm := cam.project_ray_normal(vp)
			var q := PhysicsRayQueryParameters3D.create(from, from + nrm * 40.0)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				print("H1LINE px (%.0f,%.0f) no hit" % [sx, sy]); continue
			var col = hit.collider
			var nm := "?"
			if col is Node: nm = String(col.name)
			var par := ""
			if col is Node and col.get_parent() != null: par = String(col.get_parent().name)
			var pos: Vector3 = hit.position
			var n: Vector3 = hit.normal
			print("H1LINE px (%.0f,%.0f) hit %s (parent %s) at (%.3f, %.3f, %.3f) normal (%.2f, %.2f, %.2f)" % [sx, sy, nm, par, pos.x - org.x, pos.y, pos.z - org.z, n.x, n.y, n.z])
	quit(0)
