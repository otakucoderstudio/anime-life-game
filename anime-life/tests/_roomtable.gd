# THE TABLE, ONE ROOM PER PROCESS. For each East Town seamless room: the room mesh's cull_mode, and four rays from
# inside at eye height 1.60 m (+x, -x, +z, -z) naming the body each one meets and how far. A room whose own collider
# is never the nearest body on a side is closed by a neighbour's wall, not by its own.
extends SceneTree
func _initialize() -> void:
	var want := OS.get_environment("KIT")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == want and dr.is_empty(): dr = d
	if dr.is_empty(): print("ROOMTABLE %s -> no such door" % want); quit(); return
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 8: await process_frame
	var room: Node3D = m.get("interior") as Node3D
	if room == null: print("ROOMTABLE %s -> no interior" % want); quit(); return
	var org: Vector3 = room.global_position
	var cull := -9
	var tris := 0
	for n in room.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		if String(mi.name) != want: continue
		var mat := mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null
		if mat is StandardMaterial3D: cull = (mat as StandardMaterial3D).cull_mode
		for s in mi.mesh.get_surface_count():
			var idx = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			if idx != null: tris += idx.size() / 3
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var cam := Vector3(org.x - 1.54, 1.60, org.z - 1.10)
	var row := "ROOMTABLE %-18s org (%.2f, %.2f, %.2f)  cam (%.2f, 1.60, %.2f)  cull %d  tris %d" % [want, org.x, org.y, org.z, cam.x, cam.z, cull, tris]
	for pair in [["+x", Vector3(1,0,0)], ["-x", Vector3(-1,0,0)], ["+z", Vector3(0,0,1)], ["-z", Vector3(0,0,-1)]]:
		var dir: Vector3 = pair[1]
		var q := PhysicsRayQueryParameters3D.create(cam, cam + dir * 10.0)
		q.collide_with_areas = false
		var r := sp.intersect_ray(q)
		if r.is_empty():
			row += "  %s: NOTHING(10m)" % pair[0]
		else:
			row += "  %s: %s %.3fm" % [pair[0], String((r.collider as Node).name), cam.distance_to(r.position)]
	print(row)
	quit()
