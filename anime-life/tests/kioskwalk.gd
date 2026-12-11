extends SceneTree
# S1 kiosk v2 + stair: ray probes along both flights, then a character walk: drop the player at the stair foot and push it up with its own physics
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "x"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var o := Vector3(9.7, 0, -67.0)
	var ss := root.world_3d.direct_space_state
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(90)), o + Vector3(0, -4, 0))
	var fails := 0
	for z in [0.6, -0.6]:
		for xi in [3, 8, 13, 18, 23]:
			var x: float = (xi if z > 0 else 26 - xi) * 0.1 if z > 0 else xi * 0.1 + 0.3
			var top := xf * Vector3(x, 4.6, z); var bot := xf * Vector3(x, -1, z)
			var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(top, bot))
			print("PROBE z=", z, " x=", x, " y_world=", snappedf(h.position.y, 0.01) if h.size() > 0 else -99.0, " by ", h.collider.get_path() if h.size() > 0 else "")
	var foot := xf * Vector3(0.2, 0.4, 0.6)
	p.teleport(foot); p.yaw = deg_to_rad(90) + PI / 2.0
	for i in 30: await physics_frame
	print("PLAYER start ", p.global_position)
	# real character walk: forward key up flight 1, cross the landing, then up flight 2
	var Y := {"ahead": 0.0, "back": PI}
	p.yaw = 0.0; p.pitch = 0.0
	Input.action_press("ui_up")
	var t := 0
	while t < 400 and p.global_position.z > -70.4:
		await physics_frame; t += 1
	print("WALK1 end ", p.global_position, " frames=", t)
	Input.action_release("ui_up")
	# shift to flight 2's lane (x 9.1) by strafing on the landing, then turn back toward +z
	p.yaw = deg_to_rad(90.0)   # face -x? (yaw 0 faces -z, positive yaw turns left)
	Input.action_press("ui_up")
	t = 0
	while t < 120 and p.global_position.x > 9.1:
		await physics_frame; t += 1
	Input.action_release("ui_up")
	print("LANE ", p.global_position, " frames=", t)
	p.yaw = PI
	Input.action_press("ui_up")
	t = 0
	while t < 500 and p.global_position.z < -66.0:
		await physics_frame; t += 1
	Input.action_release("ui_up")
	print("WALK2 end ", p.global_position, " frames=", t, " (top of stair is y about +0.3 at z about -67.5)")
	var shots := [["s1", Vector3(9.7, 1.7, -56), 0.0, -0.05], ["s2", Vector3(19, 3.0, -76), 130.0, -0.15], ["s3", Vector3(9.7, 1.9, -64.8), 0.0, -0.7], ["s4", Vector3(10.3, -1.3, -68.4), 0.0, 0.1]]
	for s in shots:
		p.teleport(s[1]); p.yaw = PI + deg_to_rad(s[2]) if s[2] != 0.0 else 0.0; p.pitch = s[3]
		for i in 4: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/ln_%s_%s.png" % [tag, s[0]])
	quit()
