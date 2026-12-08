extends SceneTree
# Name the object standing in H1's doorway instead of interpreting it from a picture: a ray through the pixels that show
# it, then every mesh whose world AABB overlaps the opening's slab, with widths in millimetres.
const ROOM := "et_house_1_int"
const FRONT_INNER := -2.267
const DOOR_X0 := 1.0610
const DOOR_X1 := 1.9010

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter(ROOM, Vector3(0, 0, -40))
	for i in 90: await process_frame
	var org: Vector3 = m.interior.global_position
	var cam := Camera3D.new(); cam.fov = 72.0; root.add_child(cam); cam.current = true
	cam.global_position = org + Vector3(2.75, 1.42, FRONT_INNER + 1.05)
	cam.look_at(org + Vector3(1.4810, 1.2500, FRONT_INNER), Vector3.UP)
	for i in 12: await physics_frame
	for px in [Vector2(600, 450), Vector2(600, 300), Vector2(620, 600)]:
		var o: Vector3 = cam.project_ray_origin(px)
		var d: Vector3 = cam.project_ray_normal(px)
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 6.0)
		var st: PhysicsDirectSpaceState3D = cam.get_world_3d().direct_space_state
		var h: Dictionary = st.intersect_ray(q)
		if h.is_empty():
			print("OBJ pixel %s: no hit" % str(px))
		else:
			print("OBJ pixel %s: hit %s at room %s, distance %.3f" % [str(px), str(h.collider.name), str((h.position as Vector3) - org), o.distance_to(h.position)])
	print("OBJ scanning meshes overlapping x %.3f..%.3f, z %.3f..%.3f" % [DOOR_X0, DOOR_X1, FRONT_INNER - 0.20, FRONT_INNER + 0.20])
	var stack: Array = [m.interior]
	while stack.size() > 0:
		var n = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		var a: AABB = mi.global_transform * mi.get_aabb()
		var amin: Vector3 = a.position - org
		var amax: Vector3 = a.end - org
		if amax.x < DOOR_X0 or amin.x > DOOR_X1: continue
		if amax.z < FRONT_INNER - 0.20 or amin.z > FRONT_INNER + 0.20: continue
		var inside: float = minf(amax.x, DOOR_X1) - maxf(amin.x, DOOR_X0)
		print("OBJ   %s (parent %s): x %.4f..%.4f (%.1f mm), y %.3f..%.3f, z %.4f..%.4f, inside the opening %.1f mm" % [
			String(mi.name), String(mi.get_parent().name), amin.x, amax.x, (amax.x - amin.x) * 1000.0,
			amin.y, amax.y, amin.z, amax.z, inside * 1000.0])
	quit()
