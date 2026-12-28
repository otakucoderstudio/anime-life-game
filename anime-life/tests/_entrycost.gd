# WHAT DOES BUILDING THE ROOM COST WHEN THE PLAYER CROSSES THE THRESHOLD?
# Wall-clock around the _enter_seamless call, three entries to the same house and three to different ones.
# INSTRUMENT: Time.get_ticks_usec either side of the call, CPU only. It is BLIND to the GPU upload of the new
# meshes and to the first frame that draws them, so this is a lower bound on what the player feels, not the total.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	var doors: Array = m.get("doors")
	var h2: Dictionary = {}
	var h4: Dictionary = {}
	for dr in doors:
		if String(dr.get("kind", "")) == "et_house_2_int" and h2.is_empty(): h2 = dr
		if String(dr.get("kind", "")) == "et_house_4_int" and h4.is_empty(): h4 = dr
	for pass_i in 3:
		var t0 := Time.get_ticks_usec()
		m.call("_enter_seamless", h2)
		var t1 := Time.get_ticks_usec()
		for i in 6: await process_frame
		print("ENTRYCOST house2 entry %d: build %.2f ms  children %d" % [pass_i + 1, float(t1 - t0) / 1000.0, (m.get("interior") as Node).get_child_count()])
		m.call("exit_interior")
		for i in 6: await process_frame
	var t2 := Time.get_ticks_usec()
	m.call("_enter_seamless", h4)
	var t3 := Time.get_ticks_usec()
	print("ENTRYCOST house4 first entry: build %.2f ms" % [float(t3 - t2) / 1000.0])
	m.call("exit_interior")
	for i in 6: await process_frame
	# and the same house again after it was dropped: does it rebuild
	var t4 := Time.get_ticks_usec()
	m.call("_enter_seamless", h2)
	var t5 := Time.get_ticks_usec()
	print("ENTRYCOST house2 after exit and re-entry: build %.2f ms" % [float(t5 - t4) / 1000.0])
	quit()
