extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	var doors: Array = m.get("doors")
	var h2: Dictionary = {}
	for dr in doors:
		if String(dr.get("kind", "")) == "et_house_2_int" and h2.is_empty(): h2 = dr
	print("PREB door kind %s org %s" % [String(h2.get("kind","")), str(h2.get("org", "MISSING"))])
	var t0 := Time.get_ticks_usec()
	m.call("_prebuild_seamless", h2)
	var t1 := Time.get_ticks_usec()
	print("PREB prebuild done in %.2f ms" % [float(t1 - t0) / 1000.0])
	for i in 6: await process_frame
	print("PREB cache %s key %s" % [str(m.get("_room_cache")), String(m.get("_room_cache_key"))])
	quit()
