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
	for lz in [-10.4, -5.2, 5.2, 10.4]:   # the checkpoint (x -565) lanes: the raised boom arm stands vertical at each lane centre, so walk beside the post
		for hy in [0.6, 1.1, 1.7]:
			for off in [-0.85, 0.85]:
				var hit2: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-580, hy, 235 + lz + off), Vector3(-550, hy, 235 + lz + off)))
				if not hit2.is_empty(): print("ZN checkpoint lane blocked z ", 235 + lz + off, " y ", hy, " at x ", hit2.position.x); ok = false
	# harbour: deck top 1.0, ramp reaches the land at y 0; sea-side edge keeps the deck at 1.0
	var dk: float = _floor(m, Vector3(-600, 0, -185)); print("ZN harbour deck y ", dk); ok = ok and absf(dk - 1.0) < 0.1
	var rp: float = _floor(m, Vector3(-572, 0, -166), 5.0); print("ZN harbour ramp mid y ", rp); ok = ok and rp > 0.25 and rp < 0.45
	var sp: float = _floor(m, Vector3(-577.2, 0, -164.5), 5.0); print("ZN harbour steps mid y ", sp); ok = ok and sp > 0.35 and sp < 0.65
	var rf: float = _floor(m, Vector3(-572, 0, -162.5), 5.0); print("ZN harbour ramp foot y ", rf); ok = ok and rf > -0.1 and rf < 0.2
	var dq: float = _floor(m, Vector3(-588, 0, -180)); print("ZN harbour deck mid y ", dq); ok = ok and absf(dq - 1.0) < 0.1
	var sb: float = _floor(m, Vector3(-465, 0, 287)); print("ZN seam blend north crest y ", sb); ok = ok and sb > 10.0
	var sa: float = _floor(m, Vector3(-465, 0, 306)); print("ZN seam blend north apron y ", sa); ok = ok and sa > -0.2 and sa < 0.2
	var sc2: float = _floor(m, Vector3(-465, 0, 183)); print("ZN seam blend south crest y ", sc2); ok = ok and sc2 > 10.0
	print("ZN ", "PASS" if ok else "FAIL")
	quit()
