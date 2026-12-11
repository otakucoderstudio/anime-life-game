extends SceneTree
# Ride test: the player stands in a car while the set runs. The offset to the car must stay put (no sliding, no push-off),
# and the player must still be inside the car at the end.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var t = m.train
	var p = m.player
	t.set_process(false)
	t.set_physics_process(false)
	t.dir = -1.0
	t.z = 30.0
	t.dwell = 0.0
	t._armed = false
	t.phase = "run"
	t._place()
	for i in 4: await physics_frame
	var car: Node3D = t._cars[2]
	var target: Vector3 = car.global_position + Vector3(0.0, 1.75, 0.0)
	p.teleport(target)
	for i in 24: await physics_frame      # let him drop onto the car floor before the ride is measured
	# measured in the car's own space: a world-space offset changes when the car pitches on the ramp, which is the
	# car turning under the rider, not the rider sliding
	var off0: Vector3 = car.to_local(p.global_position)
	
	var z0: float = t.z
	var worst := 0.0
	for i in 180:
		t.step(1.0 / 60.0)
		await physics_frame
		var off: Vector3 = car.to_local(p.global_position)
		worst = maxf(worst, Vector2(off.x - off0.x, off.z - off0.z).length())
	var off1: Vector3 = car.to_local(p.global_position)
	var moved: float = absf(t.z - z0)
	var still_in: bool = absf(p.global_position.x - t._x) < 1.42 and absf(off1.z) < 8.5
	print("XX train moved %.2f m, offset drift worst %.3f m, end dx %.3f dz %.3f dy %.3f, inside=%s" % [moved, worst, off1.x - off0.x, off1.z - off0.z, off1.y - off0.y, str(still_in)])
	# get off at an open door
	t._set_doors(true)
	for i in 4: await physics_frame
	var riding_before: bool = t.is_riding()
	t.get_off()
	for i in 6: await physics_frame
	var off_ok: bool = (not t.is_riding()) and absf(p.global_position.x - t._x) > 1.5
	print("XX getoff riding_before=", riding_before, " riding_after=", t.is_riding(), " player_x=", p.global_position.x, " ok=", off_ok)
	if not off_ok: worst = 99.0
	print("XX RESULT ", "PASS" if (moved > 5.0 and worst < 0.35 and still_in) else "FAIL")
	quit()
