extends SceneTree
# S1: kiosk top -> stair down -> doorway -> platform, with the player's own physics. TAG env names the renders.
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "x"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var dx := float(OS.get_environment("DX")) if OS.get_environment("DX") != "" else 0.0
	var dz := float(OS.get_environment("DZ")) if OS.get_environment("DZ") != "" else 0.0
	var shots := [["d1", Vector3(9.7, 1.7, -56), 0.0, -0.05], ["d2", Vector3(12.5, -2.6, -62), 0.0, -0.1], ["d3", Vector3(14, -2.6, -67.2), PI / 2.0, -0.1]]
	# walk first (renders after, so the player ends on the platform)
	p.teleport(Vector3(9.1 + dx, 0.5, -66.6 + dz)); p.yaw = 0.0; p.pitch = 0.0
	for i in 40: await physics_frame
	print("START ", p.global_position)
	await _walk(p, 0.0, func(): return p.global_position.z < -69.6 + dz, 500)           # down flight 2 (local x up = world -z)
	print("FLIGHT2 ", p.global_position)
	await _walk(p, -PI / 2.0, func(): return p.global_position.x > 10.3 + dx, 200)       # across the landing to the flight 1 lane
	await _walk(p, PI, func(): return p.global_position.z > -67.4 + dz, 700)             # down flight 1 (world +z)
	print("FOOT ", p.global_position)
	await _walk(p, -PI / 2.0, func(): return p.global_position.x > 12.0 + dx, 300)       # through the doorway onto the platform
	var ok: bool = p.global_position.x > 11.9 + dx and absf(p.global_position.y - (-4.0)) < 0.5
	print("PLATFORM ", p.global_position, " ", "PASS" if ok else "FAIL")
	for s in shots:
		p.teleport(s[1] + Vector3(dx, 0, dz)); p.yaw = PI + s[2] if s[2] != 0.0 else PI; p.pitch = s[3]
		for i in 6: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/ln_%s_%s.png" % [tag, s[0]])
	quit()
func _walk(p, yaw: float, done: Callable, frames: int) -> void:
	p.yaw = yaw
	Input.action_press("ui_up")
	var t := 0
	while t < frames and not done.call():
		await physics_frame; t += 1
	Input.action_release("ui_up")
