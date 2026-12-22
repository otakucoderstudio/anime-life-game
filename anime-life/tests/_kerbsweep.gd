# EVERY EAST TOWN DOOR, THE SAME WALK. For each et_ door: start on the road side of it, press forward, and report
# whether the body got up onto the pavement and into the door, and what the climb did on the way - so the kerb that
# refuses (if there is one) names itself instead of being hunted by hand.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_kerbsweep.gd
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	var t0 := Time.get_ticks_msec()
	var n := 0
	var stuck := []
	for d in m.doors:
		var kind := String(d.get("kind", ""))
		if not kind.begins_with("et_"): continue
		if Time.get_ticks_msec() - t0 > 45000:
			print("SWEEP time guard: swept %d doors" % n)
			break
		n += 1
		var dp := Vector3(float(d.p[0]), 0.0, float(d.p[2]))
		# the road side: the offset the pavement instrument used, normalised to 4.3 m from the door
		# THE APPROACH IS THE DOOR'S OWN. Every door record carries `ret`, the spot the player is put at when they
		# come back out of that door, so ret - p is the door's outward normal and ret is where a player stands in
		# front of it. Two earlier sweeps placed bodies from a remembered offset and from a ground-drop heuristic and
		# both put them on the wrong side of the door.
		var ret := Vector3(float(d.ret[0]), 0.0, float(d.ret[2]))
		var off: Vector3 = ret - dp
		if off.length() < 0.5: off = Vector3(-2.5, 0.0, 3.49).normalized() * 4.3
		p.teleport(dp + off + Vector3(0, 0.10, 0))
		var aim: Vector3 = dp - (dp + off)
		p.yaw = atan2(-aim.x, -aim.z)
		for i: int in 5: await physics_frame
		var a0: int = int(p._climb_arms); var l0: int = int(p._lifts)
		var y0: float = p.global_position.y
		var maxy := y0
		var p0: Vector3 = p.global_position
		var g0: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(dp + off + Vector3(0, 3.0, 0), dp + off + Vector3(0, -3.0, 0)))
		var g1: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(dp + Vector3(0, 3.0, 0), dp + Vector3(0, -3.0, 0)))
		var kerb := (float(g1.position.y) - float(g0.position.y)) if (not g0.is_empty() and not g1.is_empty()) else NAN
		Input.action_press("ui_up")
		var got := false
		for i: int in 150:
			await physics_frame
			maxy = maxf(maxy, p.global_position.y)
			if m.inside_kind != "":
				got = true
				break
		Input.action_release("ui_up")
		var arms: int = int(p._climb_arms) - a0
		var lifts: int = int(p._lifts) - l0
		var moved: float = Vector2(p.global_position.x - p0.x, p.global_position.z - p0.z).length()
		var verdict := "ENTERED" if got else ("PLACEMENT" if moved < 0.5 else "BLOCKED")
		if got:
			m.exit_interior()
			for i: int in 6: await process_frame
		else:
			stuck.append("%s (%.1f,%.1f) %s moved %.2f rose %.3f kerb %.3f arms %d lifts %d" % [kind, dp.x, dp.z, verdict, moved, maxy - y0, kerb, arms, lifts])
		print("SWEEP %s (%.1f,%.1f) %s moved %.2f rose %.3f kerb %.3f arms %d lifts %d" % [kind, dp.x, dp.z, verdict, moved, maxy - y0, kerb, arms, lifts])
	print("SWEEP done: %d doors, %d stuck" % [n, stuck.size()])
	for s in stuck: print("SWEEP NOT-ENTERED %s" % s)
	quit(0)
