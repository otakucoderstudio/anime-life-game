extends SceneTree
# Corporate office C1: renders + a real character walk: door, lobby, U-stair to the 3rd floor (slab top y 7.25). TAG env names the renders.
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "x"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var O := Vector3(141, 0, -124)
	var shots := [["o1", Vector3(141, 1.8, -150), 0.0, 0.1], ["o2", Vector3(165, 2.5, -146), 0.4, 0.15], ["o3", Vector3(141, 1.6, -137), 0.0, 0.0], ["o4", Vector3(141, 1.6, -126), 0.0, 0.0]]
	for s in shots:
		p.teleport(s[1]); p.yaw = PI + s[2] if s[2] != 0.0 else PI; p.pitch = s[3]
		for i in 20: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/ln_%s_%s.png" % [tag, s[0]])
	if m.has_node("FarField/CorpOffice"):
		p.teleport(O + Vector3(0, 0.3, -12)); p.yaw = PI; p.pitch = 0.0
		for i in 40: await physics_frame
		await _walk(p, PI, func(): return p.global_position.z > O.z - 3.0, 400)   # through the front door into the lobby
		print("LOBBY ", p.global_position)
		# lobby is entered at local z -3; go to local z 0.8 (south of the stair wall, x free), then east to the flight lane x 5.2, then north up the flight
		await _walk(p, PI, func(): return p.global_position.z > O.z + 0.9, 300)
		print("A ", p.global_position - O)
		await _walk(p, -PI / 2.0, func(): return p.global_position.x > O.x + 5.2, 400)
		print("B ", p.global_position - O)
		await _walk(p, PI, func(): return p.global_position.z > O.z + 5.1, 900)
		print("C landing ", p.global_position - O)
		var ss := root.world_3d.direct_space_state
		for yy in [0.1, 0.5, 1.2]:
			var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(O + Vector3(5.2, yy, 0.6), O + Vector3(5.2, yy, 3.0)))
			if h.size() > 0:
				var cs: CollisionShape3D = h.collider.shape_owner_get_owner(h.shape)
				print("RAY y=", yy, " hit at local z=", snappedf(h.position.z - O.z, 0.01), " box ", (cs.shape as BoxShape3D).size, " at ", cs.position)
			else: print("RAY y=", yy, " no hit")
		await _walk(p, -PI / 2.0, func(): return p.global_position.x > O.x + 7.0, 200)
		await _walk(p, 0.0, func(): return p.global_position.z < O.z + 1.8, 900)
		print("F3 y=", snappedf(p.global_position.y, 0.01), " want 7.25 ", "PASS" if absf(p.global_position.y - 7.25) < 0.4 else "FAIL", " pos=", p.global_position)
	quit()
func _walk(p, yaw: float, done: Callable, frames: int) -> void:
	p.yaw = yaw
	Input.action_press("ui_up")
	var t := 0
	while t < frames and not done.call():
		await physics_frame; t += 1
	Input.action_release("ui_up")
