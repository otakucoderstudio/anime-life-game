# INSIDE A SEAMLESS ROOM: does the body stand on a visible floor?
#   AL_STILL_OUT=/tmp/room_before.png xvfb-run -a godot --path . --fixed-fps 60 -s tests/_roomstill.gd
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 8: await process_frame
	var si = m.find_child("ShellInstaller", true, false)
	if si == null: print("ROOMSTILL no ShellInstaller"); quit(1); return
	var dr: Dictionary = {}
	for e in si.plan:
		if String(e.l.id) != "G2": continue
		dr = si.door_for(e)
		# the district fills these in on the way to the door record (district.gd:734-742); door_for itself does not
		var hz_room: float = float(si.spec_for(e).hz)
		var inner: float = float(e.l.get("_inner_front", float(e.l.cz) - 3.85))
		dr["org"] = [float(e.l.cx), 0.0, inner + hz_room]
		dr["threshold"] = float(e.l.get("_threshold", 0.0))
		dr["floor_out"] = inner - (float(e.l.cz) + float(si._tower_door(String(e.tower)).get("z", -4.15)))
		dr["yaw"] = deg_to_rad(float(e.rot))
	if dr.is_empty(): print("ROOMSTILL no G2 door"); quit(1); return
	m._enter_seamless(dr)
	for i: int in 2: await process_frame
	var it = m.interior
	if it == null: print("ROOMSTILL no interior"); quit(1); return
	var thr: float = float(dr.get("threshold", 0.0))
	print("ROOMSTILL room node y %.4f, threshold %.4f" % [it.global_position.y, thr])
	# the body, standing where a player walks in
	var feet: Vector3 = it.to_global(Vector3(0.0, thr + 0.55, -1.2))
	m.player.global_position = feet
	for i: int in 3: await process_frame
	# WHERE IS THE VISIBLE FLOOR, in numbers: a ray straight down from above the body, against everything in the room.
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var from: Vector3 = it.to_global(Vector3(0.0, 3.0, -1.2))
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -3.0, 0))
	q.exclude = [m.player.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	print("ROOMSTILL floor under the body: ray from y %.3f hits y %.4f %s" % [from.y, float(hit.get("position", Vector3.ZERO).y) if not hit.is_empty() else -99.0, str(hit.get("collider", null))])
	var lo := 1e9; var hi := -1e9; var n := 0
	for mi in it.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		lo = minf(lo, ab.position.y); hi = maxf(hi, ab.end.y); n += 1
		print("ROOMSTILL mesh %-28s y %.4f..%.4f  x %.2f..%.2f z %.2f..%.2f  tris %d" % [String((mi as Node).name), ab.position.y, ab.end.y, ab.position.x, ab.end.x, ab.position.z, ab.end.z, (mi as MeshInstance3D).mesh.get_faces().size() / 3])
	print("ROOMSTILL %d visible meshes, lowest y %.4f, highest y %.4f" % [n, lo, hi])
	# WHERE THE FLOOR PLANE ACTUALLY IS: every horizontal triangle of the placeholder mesh, by height.
	for mi in it.find_children("*", "MeshInstance3D", true, false):
		var mm: MeshInstance3D = mi
		var f: PackedVector3Array = mm.mesh.get_faces()
		var hist := {}
		for t in range(0, f.size(), 3):
			var a: Vector3 = mm.global_transform * f[t]
			var b: Vector3 = mm.global_transform * f[t + 1]
			var c: Vector3 = mm.global_transform * f[t + 2]
			var ny: float = (b - a).cross(c - a).normalized().y
			if absf(ny) > 0.9:
				var key := "%.3f" % a.y
				hist[key] = int(hist.get(key, 0)) + 1
		if not hist.is_empty(): print("ROOMSTILL %s horizontal tri heights: %s" % [String(mm.name), str(hist)])
	quit(0)
