extends SceneTree
# Zones v3 stage 1: the player can stand in the west, east and south zones (floor under them), walls hold at the outer edge, screenshots of each. env OUT prefix.
func _floor(m, p: Vector3, top := 50.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, top, 0), p + Vector3(0, -50, 0))
	var r: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if not r.is_empty() else -999.0
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var ok := true
	for spot in [["west", Vector3(-600, 0, 330)], ["east", Vector3(650, 0, 300)], ["south", Vector3(50, 0, 450)], ["west_hw", Vector3(-600, 0, 235)], ["east_hw", Vector3(650, 0, 235)], ["west_coast", Vector3(-540, 0, -180)], ["west_town", Vector3(-600, 0, -112)], ["tunnel_w", Vector3(-430, 0, 235)], ["tunnel_e", Vector3(540, 0, 235)], ["range_w", Vector3(-600, 0, 400)]]:
		var f: float = _floor(m, spot[1], 5.0 if String(spot[0]).begins_with("tunnel") else 50.0); var good: bool = f > -0.2 and f < 0.3
		print("ZN ", spot[0], " floor ", snappedf(f, 0.01), " ", "ok" if good else "BAD"); ok = ok and good
		m.get_node("Player").teleport(spot[1] + Vector3(0, 0.3, 0))
		for i in 10: await process_frame
		if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + spot[0] + ".png")
	var w: float = _floor(m, Vector3(-760, 0, 100))
	print("ZN outside floor ", w, " (expect none)"); ok = ok and w < -100.0
	for tx in [-515.0, -430.0, -345.0, 455.0, 540.0, 625.0]:
		var hit: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(tx, 1.2, 225), Vector3(tx, 1.2, 245)))
		print("ZN tunnel clear x ", tx, " ", hit.is_empty()); ok = ok and hit.is_empty()
	for lz in [-10.4, -5.2, 5.2, 10.4]:   # the checkpoint (x -565) lanes must be open at body height and chest height
		for hy in [0.6, 1.1, 1.7]:
			var hit2: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-580, hy, 235 + lz), Vector3(-550, hy, 235 + lz)))
			if not hit2.is_empty(): print("ZN checkpoint lane blocked z ", 235 + lz, " y ", hy, " at x ", hit2.position.x); ok = false
	print("ZN ", "PASS" if ok else "FAIL")
	quit()
