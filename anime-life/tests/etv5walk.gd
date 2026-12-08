extends SceneTree
# WALK ACCEPTANCE for the level-1 stairwell of et_house_5_int, on the real player controller in the real room.
# The route is four flights in a switchback: A up (x 1.4944, z falling), landing, B up (x 2.3944, z rising),
# level-1 floor 3.3800, C up (x 1.4944, z falling), landing, D up (x 2.3944, z rising), level-2 floor 6.3800.
# Waypoints are the collider's own tread tops, so a stop is reached only when the feet land on the surface
# the file names for it. A run passes only if he never leaves the surface he is walking on.
# Last: the ceiling over the stairs, looked at from below, because v19 removed a face that faced -y there.
var m: Node
var pl: CharacterBody3D
var stub: Stub
var org: Vector3

class Stub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	var base := Control.new()
	var knob := Control.new()
	var btn := Control.new()
	var sbtn := Control.new()
	var mbtn := Control.new()
	var pbtn := Control.new()
	var qbtn := Control.new()
	var sitbtn := Button.new()
	var slpbtn := Button.new()
	var dncbtn := Button.new()
	var vbtn := Button.new()
	var cbtn := Button.new()
	var obtn := Button.new()
	var obtn2 := Button.new()
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_5_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	pl = m.player
	org = m.interior.global_position
	if pl.touch == null:
		stub = Stub.new(); root.add_child(stub); pl.touch = stub
	else:
		stub = null
	pl.yaw = 0.0
	print("V5WALK room org %.3f %.3f %.3f" % [org.x, org.y, org.z])
	await _run1()
	await _ceiling()
	print("V5WALK done")
	quit()

func _floor_under() -> float:
	var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, 0.2, 0), pl.global_position + Vector3(0, -6, 0))
	q.exclude = [pl.get_rid()]
	var h := pl.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y - org.y if not h.is_empty() else -99.0

func _drive(v: Vector2, sp: bool) -> void:
	if stub != null:
		stub.move = v; stub.sprint = sp
	else:
		pl.touch.move = v; pl.touch.sprint = sp

func _step_to(wp: Vector3, max_frames: int) -> bool:
	var target := org + wp
	for i in max_frames:
		var d := target - pl.global_position
		d.y = 0.0
		if d.length() < 0.12:
			_drive(Vector2.ZERO, false)
			for k in 6: await physics_frame
			return true
		d = d.normalized()
		_drive(Vector2(d.x, d.z), false)
		await physics_frame
	_drive(Vector2.ZERO, false)
	return false

func _run1() -> void:
	pl.teleport(org + Vector3(1.4944, 0.34, 2.60)); pl.yaw = 0.0
	for i in 20: await physics_frame
	print("V5WALK run1 start: feet %.4f floor %.4f" % [pl.global_position.y - org.y, _floor_under()])
	var wps: Array = []
	var surf: Array = []
	var exp: Array = []
	# approach and flight A, climbing as z falls, on the collider's tread tops
	wps.append(Vector3(1.4944, 0, 2.35)); surf.append("ground floor 0.2600"); exp.append(0.26)
	var a_tops := [0.455, 0.65, 0.845, 1.04, 1.235, 1.43, 1.625]
	var a_z := [1.6832, 1.3832, 1.0832, 0.7832, 0.4832, 0.1832, -0.1168]
	for i in 7:
		wps.append(Vector3(1.4944, 0, a_z[i])); surf.append("flight A tread %d %.4f" % [i + 1, a_tops[i]]); exp.append(a_tops[i])
	# mid landing, then across to flight B's foot
	wps.append(Vector3(1.4944, 0, -0.70)); surf.append("mid landing 1.8200"); exp.append(1.82)
	wps.append(Vector3(2.3944, 0, -0.70)); surf.append("mid landing 1.8200"); exp.append(1.82)
	var b_tops := [2.015, 2.21, 2.405, 2.6, 2.795, 2.99, 3.185]
	var b_z := [-0.1168, 0.1832, 0.4832, 0.7832, 1.0832, 1.3832, 1.6832]
	for i in 7:
		wps.append(Vector3(2.3944, 0, b_z[i])); surf.append("flight B tread %d %.4f" % [i + 1, b_tops[i]]); exp.append(b_tops[i])
	# level 1 floor, across to flight C's foot
	wps.append(Vector3(2.3944, 0, 2.60)); surf.append("level 1 floor 3.3800"); exp.append(3.38)
	wps.append(Vector3(1.4944, 0, 2.35)); surf.append("level 1 floor 3.3800"); exp.append(3.38)
	var c_tops := [3.5675, 3.755, 3.9425, 4.13, 4.3175, 4.505, 4.6925]
	for i in 7:
		wps.append(Vector3(1.4944, 0, a_z[i])); surf.append("flight C tread %d %.4f" % [i + 1, c_tops[i]]); exp.append(c_tops[i])
	wps.append(Vector3(1.4944, 0, -0.70)); surf.append("upper landing 4.8875"); exp.append(4.8875)
	wps.append(Vector3(2.3944, 0, -0.70)); surf.append("upper landing 4.8875"); exp.append(4.8875)
	var d_tops := [5.0675, 5.255, 5.4425, 5.63, 5.8175, 6.005, 6.1925]
	for i in 7:
		wps.append(Vector3(2.3944, 0, b_z[i])); surf.append("flight D tread %d %.4f" % [i + 1, d_tops[i]]); exp.append(d_tops[i])
	wps.append(Vector3(2.3944, 0, 2.60)); surf.append("level 2 floor 6.3800"); exp.append(6.38)
	var fell := false; var where := ""; var reached := 0
	for i in wps.size():
		var ok := await _step_to(wps[i], 300)
		var feet := pl.global_position.y - org.y
		var fl := _floor_under()
		var land: bool = ok and absf(feet - float(exp[i])) <= 0.2000
		if land: reached += 1
		print("V5WALK run1 wp%d x %.4f z %.4f feet %.4f on %s expected %.4f reach %s land %s" % [i, pl.global_position.x - org.x, pl.global_position.z - org.z, feet, surf[i], float(exp[i]), str(ok), str(land)])
		if not ok and pl.get_slide_collision_count() > 0:
			for ci in range(pl.get_slide_collision_count()):
				var cc := pl.get_slide_collision(ci)
				print("   HIT wp%d collider %s normal %s at x %.4f y %.4f z %.4f" % [i, str(cc.get_collider().name), str(cc.get_normal()), cc.get_position().x - org.x, cc.get_position().y - org.y, cc.get_position().z - org.z])
		if feet < fl - 0.45 and fl > -50.0:
			fell = true; where = "wp%d at x %.3f z %.3f" % [i, pl.global_position.x - org.x, pl.global_position.z - org.z]
			break
	print("V5WALK run1 %s stops %d of %d%s" % ["FELL " if fell else "PASS", reached, wps.size(), where])

func _ceiling() -> void:
	# Headroom at her stop: flight B tread 7, x 2.3944 z 1.6832, tread top 6.1925, first face above 8.9200.
	var base := org + Vector3(2.3944, 6.1925, 1.6832)
	var q := PhysicsRayQueryParameters3D.create(base + Vector3(0, 0.05, 0), base + Vector3(0, 6, 0))
	var h := pl.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		print("V5WALK headroom ray found nothing above the top tread")
	else:
		print("V5WALK headroom at flight B tread 7: first face y %.4f, headroom %.4f (she states 8.9200 and 2.7275)" % [h.position.y - org.y, h.position.y - base.y])
	# The removed face was a -y face at x 2.84435, y 3.2 to 3.38, z 1.8332 to 3.3146: stand below it and look up.
	var shots := [
		{"n": "under_the_removed_face", "at": Vector3(2.3944, 3.20, 1.60), "pitch": 55.0, "yaw": -60.0},
		{"n": "top_of_flight_b_look_up", "at": Vector3(2.3944, 3.20, 1.10), "pitch": 45.0, "yaw": -90.0},
	]
	for s in shots:
		pl.teleport(org + s["at"])
		for i in 10: await physics_frame
		pl.yaw = deg_to_rad(float(s["yaw"]))
		pl.pitch = deg_to_rad(float(s["pitch"]))
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path := "/downloads/al_h5v19_%s.png" % s["n"]
		img.save_png(path)
		print("V5WALK shot %s at x %.3f y %.3f z %.3f pitch %.0f yaw %.0f -> %s" % [s["n"], s["at"].x, s["at"].y, s["at"].z, s["pitch"], s["yaw"], path])
