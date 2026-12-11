# ENTRY WALK: can a player walk from the street into an east town house?
# Run: KIND=et_house_1_int (or et_house_2_int, et_house_5_int) godot --headless --path . --fixed-fps 60 -s tests/_etentry.gd
# The player is placed at the door return point the game itself uses (1.9 m out), faced at the door, and held forward.
# PASS: inside_kind set, and the nearest approach to the door point under 0.75 (main.gd WALK_IN_R).
# It reads about 0.31 m when the house collider hugs the drawn shell. The failure this guards against is the old
# lot-sized collider: it stops the player at 1.8643 m and inside_kind never sets.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var ff = null
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	var KIND := String(OS.get_environment("KIND"))
	if KIND == "": KIND = "et_house_1_int"
	var dr := {}
	for d in ff.et_enter_doors:
		if String(d.kind) == KIND: dr = d; break
	if dr.is_empty():
		print("ENTRY %s: no door built for this kind" % KIND); quit(1); return
	var p = m.player
	var dp := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var rt := Vector3(float(dr.ret[0]), 0.1, float(dr.ret[2]))
	p.teleport(rt)
	for i in 20: await process_frame
	p.yaw = atan2(-(dp.x - rt.x), -(dp.z - rt.z))
	for i in 6: await physics_frame
	var mind := 1e9
	var entered_at := -1
	for i in 180:
		Input.action_press("ui_up"); await physics_frame
		var g: Vector3 = p.global_position
		mind = minf(mind, Vector2(g.x - dp.x, g.z - dp.z).length())
		if String(m.inside_kind) != "" and entered_at < 0:
			entered_at = i
			break
	Input.action_release("ui_up")
	var ok: bool = String(m.inside_kind) != "" and mind < 0.75
	print("ENTRY %s start=(%.3f,%.3f) door=(%.3f,%.3f) min=%.4f entered=%d inside=%s %s" % [KIND, rt.x, rt.z, dp.x, dp.z, mind, entered_at, String(m.inside_kind), "PASS" if ok else "FAIL"])
	quit(0 if ok else 1)
