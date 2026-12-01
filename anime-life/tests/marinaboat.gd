extends SceneTree
# Walk from each pontoon spine onto the moored boat next to it (real walking), report where the player ends and at what height. SHOT saves a picture per boat.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var p = m.player; var t = p.touch; var fails := 0
	var tag := OS.get_environment("SHOT")
	# [name, spine x, boat side (+1 east / -1 west), z]
	for b in [["fishing_b", 272.0, 1, -205.0], ["fishing_a", 292.0, 1, -205.0], ["fishing_c", 292.0, -1, -206.0], ["yacht_motor", 312.0, 1, -205.0], ["yacht_sail", 312.0, -1, -205.5]]:
		p.teleport(Vector3(b[1], 0.5, b[3])); p.yaw = (-PI / 2.0) if b[2] > 0 else (PI / 2.0); p.pitch = 0.0
		for i in 40: await physics_frame
		var y0: float = p.global_position.y; var x0: float = p.global_position.x
		t.move = Vector2(0, -1)
		var ymax := -9.0; var xmax := 0.0
		for i in 150:
			await physics_frame
			ymax = maxf(ymax, p.global_position.y)
		t.move = Vector2.ZERO
		for i in 20: await physics_frame
		var dx: float = (p.global_position.x - x0) * b[2]
		print("BOAT ", b[0], " start y=", snappedf(y0, 0.01), " moved across ", snappedf(dx, 0.01), " m, end x=", snappedf(p.global_position.x, 0.01), " y=", snappedf(p.global_position.y, 0.01), " max y=", snappedf(ymax, 0.01))
		if tag != "":
			await process_frame; root.get_viewport().get_texture().get_image().save_png("/tmp/boat_%s_%s.png" % [tag, b[0]])
	# through the wheelhouse door: from the pontoon at the door's z, walk at the boat, expect to end up inside (on the boat deck, x within the wheelhouse)
	var bcj = JSON.parse_string(FileAccess.get_file_as_string("res://data/marina_boat_colliders.json"))
	for b in [["mar_fishing_boat_b", 272.0, 275.09, -205.0, 180.0], ["mar_fishing_boat_a", 292.0, 294.79, -205.0, 180.0], ["mar_fishing_boat_c", 292.0, 289.41, -206.0, 0.0], ["mar_yacht_motor_9", 312.0, 314.89, -205.0, 180.0], ["mar_yacht_sail_12", 312.0, 308.81, -205.5, 0.0]]:
		var lz := 0.0
		for bx in bcj[b[0]].boxes:
			if bx.id == "wh_stbd_lintel": lz = float(bx.center[2])
		var east: bool = b[4] > 90.0
		var wz: float = b[3] - lz if east else b[3] + lz
		p.teleport(Vector3(b[1], 0.5, wz)); p.yaw = (-PI / 2.0) if east else (PI / 2.0)
		for i in 40: await physics_frame
		t.move = Vector2(0, -1); for i in 120: await physics_frame
		t.move = Vector2.ZERO; for i in 20: await physics_frame
		var inside: bool = absf(p.global_position.x - b[2]) < 1.0 and absf(p.global_position.y - 0.75) < 0.1
		print("BOAT door ", b[0], " z=", snappedf(wz, 0.01), " end x=", snappedf(p.global_position.x, 0.01), " y=", snappedf(p.global_position.y, 0.01), " inside_wheelhouse=", inside, " ", "PASS" if inside else "FAIL")
		if not inside: fails += 1
		if tag != "":
			await process_frame; root.get_viewport().get_texture().get_image().save_png("/tmp/boat_%s_door_%s.png" % [tag, b[0]])
	print("BOAT DONE fails=", fails)
	quit()
