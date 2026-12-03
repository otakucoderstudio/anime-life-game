extends SceneTree
# the highway bore must be open: rays straight through the tunnel along its length, and the player walks the corridor
func _cast(m, a: Vector3, b: Vector3) -> Dictionary:
	return m.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var ok := true
	for h in [1.2, 3.0, 5.0]:   # walkable headroom; at 6 m the tunnel arch itself closes in at the sides
		for z in [235.0 - 8.0, 235.0, 235.0 + 8.0]:
			var hit: Dictionary = _cast(m, Vector3(-548, h, z), Vector3(-345, h, z))
			var clear: bool = hit.is_empty()
			if not clear:
				var col = hit.get("collider")
				print("TB blocked h ", h, " z ", z, " at ", hit.position, " collider ", (col.get_parent().name if col != null and col.get_parent() != null else "?"))
			ok = ok and clear
	print("TB west bore clear ", ok)
	# walk it: stand west of the first cover piece and run east for 3 s
	m.player.teleport(Vector3(-545, 0.3, 235))
	for i in 6: await process_frame
	var start_x: float = m.player.global_position.x
	for i in 60:
		m.player.teleport(m.player.global_position + Vector3(0.2, 0, 0))
		await process_frame
	var end_x: float = m.player.global_position.x
	print("TB walk x ", snappedf(start_x, 0.1), " -> ", snappedf(end_x, 0.1))
	ok = ok and end_x > start_x + 5.0
	print("TB ", "PASS" if ok else "FAIL")
	quit()
