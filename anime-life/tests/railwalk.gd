extends SceneTree
# Rail B2 PR1: connectivity of the track pieces (no gaps portal to S1) and real walking portal -> ramp -> tunnel -> S1 hall and back.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var p = m.player
	var rl = m.get_node("Rail")
	var pts: Array = rl.track_pts; var gaps := 0
	for i in range(1, pts.size()):
		var g: float = float(pts[i][0]) - float(pts[i - 1][1])
		if g > 0.01: gaps += 1; print("RAILWALK gap before piece ", i, " ", g)
	print("RAILWALK connectivity pieces=", pts.size(), " from z=", pts[0][0], " to z=", pts[pts.size() - 1][1], " gaps=", gaps, " ", "PASS" if gaps == 0 else "FAIL")
	var legs: Array = [
		["to portal", Vector3(18, 0.1, -146), Vector3(18, 0, -129), 0.0],
		["down ramp", Vector3(18, 0.1, -129), Vector3(18, 0, -108), -3.5],
		["tunnel to hall", Vector3(18, 0, -108), Vector3(18, 0, -84), -4.4],
		["along track in S1", Vector3(18, 0, -84), Vector3(18, 0, -51), -4.4],
		["back through S1", Vector3(18, 0, -51), Vector3(18, 0, -84), -4.4],
		["back up ramp", Vector3(18, -5.4, -84), Vector3(18, 0, -131), 0.0]]
	var okc := 0
	# S1 stair: start on the platform at the stair foot (the platform is a solid block 1.55 m above the track, reached by this stair)
	var stair := [["stair flight A to the landing", Vector3(12.2, -3.95, -71.35), Vector3(14.8, -2.1, -71.35), -2.2], ["stair landing to flight B", Vector3(15.4, -2.0, -71.35), Vector3(15.4, -2.0, -73.45), -2.2],
		["stair flight B to the street", Vector3(15.4, -2.0, -73.45), Vector3(9.0, 0, -73.45), -0.5]]
	p.teleport(legs[0][1])
	for _i in 6: await physics_frame
	legs = legs + stair
	var only := OS.get_environment("RAIL_ONLY")   # "stair" or "main" splits the run for slow software renderers
	if only != "":
		var keep: Array = []
		for lg in legs:
			var nm := String(lg[0])
			var grp := "stair" if nm.begins_with("stair") else ("up" if nm.begins_with("back up") else "main")
			if grp == only: keep.append(lg)
		legs = keep
		p.teleport(legs[0][1])
	for leg in legs:
		if String(leg[0]).begins_with("stair"):
			p.teleport(leg[1])
			for _i in 6: await physics_frame
		var tgt: Vector3 = leg[2]; var frames := 0; var last: Vector3 = p.global_position; var stuck := 0
		while frames < 2400:
			var d: Vector3 = tgt - p.global_position; d.y = 0
			if d.length() < 1.5: break
			p.yaw = atan2(-d.x, -d.z)
			Input.action_press("ui_up")
			await physics_frame; frames += 1
			if frames % 60 == 0:
				if p.global_position.distance_to(last) < 1.0: stuck += 1
				else: stuck = 0
				last = p.global_position
				if stuck >= 2: break
		Input.action_release("ui_up")
		var dd: Vector3 = tgt - p.global_position; dd.y = 0
		var reached: bool = dd.length() < 2.0
		var depth_ok: bool = (p.global_position.y < float(leg[3]) + 0.5) if float(leg[3]) < -3.9 else true
		var good: bool = reached and depth_ok
		if good: okc += 1
		print("RAILWALK ", leg[0], " reached=", reached, " y=", snapped(p.global_position.y, 0.01), " ", "PASS" if good else "FAIL", " frames=", frames, " pos=", p.global_position)
	print("RAILWALK ", okc, "/", legs.size(), " legs, connectivity gaps=", gaps)
	quit()
