# WALK THE WHOLE LANE. From the district side to the last frontage, printing where the body is every 20 frames, so anything that
# stops it where it should not is named by where the body stopped.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	p.teleport(Vector3(240.0, 0.1, -96.0)); p.yaw = atan2(-1.0, 0.0)
	for i: int in 6: await process_frame
	Input.action_press("ui_up")
	var f := 0
	var last: float = p.global_position.x
	var stuck := 0
	while f < 600 and p.global_position.x < 281.0:
		await physics_frame
		f += 1
		if f % 60 == 0: print("EASTFULL f=%d x=%.2f z=%.2f y=%.2f" % [f, p.global_position.x, p.global_position.z, p.global_position.y])
		if absf(p.global_position.x - last) < 0.01: stuck += 1
		else: stuck = 0
		last = p.global_position.x
		if stuck > 40:
			print("EASTFULL STUCK at x=%.2f z=%.2f y=%.2f after %d frames" % [p.global_position.x, p.global_position.z, p.global_position.y, f])
			break
	Input.action_release("ui_up")
	print("EASTFULL end x=%.2f z=%.2f y=%.2f frames=%d" % [p.global_position.x, p.global_position.z, p.global_position.y, f])
	quit(0)
