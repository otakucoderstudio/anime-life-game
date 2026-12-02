extends SceneTree
# speed bumps: builds all, a vehicle rolling over each type is slowed and lifted; screenshots per type. env OUT prefix
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var sb = m.get_node("SpeedBumps")
	print("SB count ", sb.bumps.size())
	var ok: bool = sb.bumps.size() == sb.PLACES.size()
	var dummy := Node3D.new(); root.add_child(dummy)
	for t in ["hump", "table", "rumble", "cushion"]:
		var b: Dictionary = {}
		for x in sb.bumps: if x.type == t: b = x; break
		var o: Vector3 = b.xf.origin; var ax: Basis = b.xf.basis
		var maxh := 0.0; var sp := 12.0
		var start: Vector3 = b.xf * Vector3(3.25 if t == "cushion" else 3.25, 0, 12)   # lane centre, 12 m before
		dummy.global_transform = Transform3D(ax, start)   # facing -z in bump space
		for i in 400:
			dummy.global_position += (-dummy.global_transform.basis.z) * sp * 0.016
			sp = sb.vehicle_step(dummy, sp, 0.016, 0.0)
			maxh = maxf(maxh, dummy.global_position.y)
			if (b.inv * dummy.global_position).z < -10.0: break
		print("SB ", t, " max lift ", snappedf(maxh, 0.001), " speed after ", snappedf(sp, 0.1))
		if maxh < 0.02 or sp > 9.5: ok = false
		if OS.get_environment("OUT") != "":
			var pl = m.get_node("Player"); var side: Vector3 = b.xf * Vector3(3.25 if t == "rumble" else 5.5, 0, 4.2 if t == "rumble" else 6.5); var to: Vector3 = o - side
			pl.teleport(Vector3(side.x, 0.2, side.z)); pl.yaw = atan2(-to.x, -to.z); pl.pitch = -0.5 if t == "rumble" else -0.3
			for i in 10: await process_frame
			root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + t + ".png")
	print("SB ", "PASS" if ok else "FAIL")
	quit()
