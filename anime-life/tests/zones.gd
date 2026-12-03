extends SceneTree
# Zones v3 stage 1: the player can stand in the west, east and south zones (floor under them), walls hold at the outer edge, screenshots of each. env OUT prefix.
func _floor(m, p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 50, 0), p + Vector3(0, -50, 0))
	var r: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	return r.position.y if not r.is_empty() else -999.0
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var ok := true
	for spot in [["west", Vector3(-540, 0, 300)], ["east", Vector3(650, 0, 300)], ["south", Vector3(50, 0, 450)], ["west_hw", Vector3(-540, 0, 235)], ["east_hw", Vector3(650, 0, 235)], ["west_coast", Vector3(-540, 0, -180)]]:
		var f: float = _floor(m, spot[1]); var good: bool = f > -0.2 and f < 0.3
		print("ZN ", spot[0], " floor ", snappedf(f, 0.01), " ", "ok" if good else "BAD"); ok = ok and good
		m.get_node("Player").teleport(spot[1] + Vector3(0, 0.3, 0))
		for i in 10: await process_frame
		if OS.get_environment("OUT") != "": root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + spot[0] + ".png")
	var w: float = _floor(m, Vector3(-760, 0, 100))
	print("ZN outside floor ", w, " (expect none)"); ok = ok and w < -100.0
	print("ZN ", "PASS" if ok else "FAIL")
	quit()
