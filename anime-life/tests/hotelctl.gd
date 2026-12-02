extends SceneTree
# H6 hotel: real character walk F1 -> roof on the U-stairs with the player's own physics. Prints the player's y after each stair.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var O := Vector3(99, 0, -172)
	p.teleport(O + Vector3(-0.8, 0.3, 0.2)); p.yaw = PI; p.pitch = 0.0
	for i in 40: await physics_frame
	print("START ", p.global_position)
	var want := [3.8, 6.9, 10.0, 13.1]
	for lv in 4:
		# to the start lane of this flight (local x -0.8, z about 0.5), facing +z
		await _walk(p, 0.0, func(): return p.global_position.z < O.z + 0.5, 120)
		await _walk(p, PI / 2.0, func(): return p.global_position.x < O.x - 0.75, 150)
		await _walk(p, PI, func(): return p.global_position.z > O.z + 3.7, 500)
		await _walk(p, -PI / 2.0, func(): return p.global_position.x > O.x + 0.8, 150)
		await _walk(p, 0.0, func(): return p.global_position.z < O.z + 1.4, 500)
		var y: float = p.global_position.y
		print("LEVEL ", lv + 1, " y=", snappedf(y, 0.01), " want=", want[lv], " ", "PASS" if absf(y - want[lv]) < 0.35 else "FAIL", " pos=", p.global_position)
	quit()
func _walk(p, yaw: float, done: Callable, frames: int) -> void:
	p.yaw = yaw
	Input.action_press("ui_up")
	var t := 0
	while t < frames and not done.call():
		await physics_frame; t += 1
	Input.action_release("ui_up")
