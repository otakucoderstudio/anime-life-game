extends SceneTree
# Real-character descent of the kiosk v3 stairs (S1 and S2): from the kiosk floor down flight 2, across the landing, down flight 1 to the shaft floor. FAIL if the player ends below the shaft floor or never gets there.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var p = m.player
	var allok := true
	for k in [["S1", Vector3(9.7, -4.0, -67.0)], ["S2", Vector3(-8.3, -4.0, 18.5)]]:
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(90)), k[1])
		p.teleport(xf * Vector3(-0.8, 4.5, -0.6))
		for _i in 10: await physics_frame
		var wps := [Vector3(2.4, 0, -0.6), Vector3(2.85, 0, 0.0), Vector3(2.4, 0, 0.6), Vector3(0.4, 0, 0.6)]
		var minY := 99.0
		for w in wps:
			var tgt: Vector3 = xf * w; var frames := 0
			while frames < 500:
				var d: Vector3 = tgt - p.global_position; d.y = 0
				if d.length() < 0.35: break
				p.yaw = atan2(-d.x, -d.z); Input.action_press("ui_up")
				await physics_frame; frames += 1
				minY = min(minY, p.global_position.y - k[1].y)
			Input.action_release("ui_up"); print("STAIRDESC wp ", w, " frames=", frames, " local=", xf.affine_inverse() * p.global_position)
		var ly: float = p.global_position.y - k[1].y
		var ok: bool = ly > -0.3 and ly < 1.0 and minY > -0.3
		# and back up: flight 1, landing, flight 2, to the kiosk floor (local y about 4.2)
		var ups := [Vector3(2.4, 0, 0.6), Vector3(2.85, 0, 0.0), Vector3(2.4, 0, -0.6), Vector3(-0.4, 0, -0.6)]
		for w in ups:
			var tgt: Vector3 = xf * w; var frames := 0
			while frames < 500:
				var d: Vector3 = tgt - p.global_position; d.y = 0
				if d.length() < 0.35: break
				p.yaw = atan2(-d.x, -d.z); Input.action_press("ui_up")
				await physics_frame; frames += 1
			Input.action_release("ui_up"); print("STAIRUP wp ", w, " frames=", frames, " local=", xf.affine_inverse() * p.global_position)
			if frames >= 500: ok = false
		var uy: float = p.global_position.y - k[1].y
		if uy < 3.8: ok = false
		if not ok: allok = false
		print("STAIRDESC ", k[0], " end local y=", snapped(ly, 0.01), " min=", snapped(minY, 0.01), " ", "PASS" if ok else "FAIL")
	print("STAIRDESC ", "ALL PASS" if allok else "FAIL")
	quit()
