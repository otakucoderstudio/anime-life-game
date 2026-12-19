# IS THE WINDOW REAL? One ray, described exactly: from inside the room, at the height of the opening, straight at the wall
# the opening is in, carried 2 m past it. What it hits, where, and which node owns it. Then the same ray in a room with no
# street panel at all, for comparison. Nothing here adjusts a camera: this answers whether the player can see out.
extends SceneTree
func _probe(m, k: String) -> void:
	m.enter(k, Vector3(9.6, 0.0, -4.0))
	for i: int in 12: await process_frame
	var room = m.interior
	if room == null: print("WINRAY %s NO ROOM" % k); return
	var win: Array = []
	for h in room._holes:
		if absf((float(h[0]) + float(h[1])) * 0.5 - float(room.door_x)) > 1.0: win = h; break
	if win.is_empty(): print("WINRAY %s no window opening" % k); return
	var wx: float = (float(win[0]) + float(win[1])) * 0.5
	var hz: float = float(win[3])
	var from: Vector3 = room.global_transform * Vector3(wx, 1.4, hz + 2.0)
	var to: Vector3 = room.global_transform * Vector3(wx, 1.4, hz - 2.0)
	var pane := ""
	if not room._street_panels.is_empty():
		var p0 := room._street_panels[0] as MeshInstance3D
		if p0 != null:
			var lp: Vector3 = room.to_local(p0.global_position)
			pane = "pane local (%.3f, %.3f, %.3f)" % [lp.x, lp.y, lp.z]
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(from, to)
	var hit: Dictionary = space.intersect_ray(rq)
	var desc := "nothing"
	if not hit.is_empty():
		var c: Object = hit.get("collider")
		var node := c as Node
		var lp2: Vector3 = room.to_local(hit.get("position"))
		desc = "%s path=%s parent=%s local_hit=(%.3f, %.3f, %.3f) dist=%.2f" % [
			String(node.name), str(node.get_path()), String(node.get_parent().name) if node.get_parent() != null else "?",
			lp2.x, lp2.y, lp2.z, from.distance_to(hit.get("position"))]
	print("WINRAY %-14s hole_z=%.3f wall_inner_z=%.3f front_z=%.3f %s | ray from local z %.2f to %.2f | HIT %s" % [
		k, hz, room._wall_inner_z, room._front_z, pane, hz + 2.0, hz - 2.0, desc])
	m.exit_interior()
	for i: int in 4: await process_frame
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var _l := OS.get_environment("AL_ROOMS")
	var _rooms: Array = _l.split(",") if _l != "" else ["apartment_a", "office", "bakery", "cafe"]
	for k in _rooms:
		await _probe(m, k)
	quit(0)
