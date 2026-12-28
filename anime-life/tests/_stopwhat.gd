# WHAT DID THE PLAYER TOUCH? Not a ray - the player's own slide collisions, which is the only record of what the
# body actually met. Same 30 deg approach as _apronangle.gd, printing frames 85-105 in full.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	var door := Vector3(269.96, 0.0, -99.09)
	var start := Vector3(268.20, 0.1, -94.60)
	p.teleport(start)
	var to: Vector3 = door - start
	p.yaw = atan2(-to.x, -to.z)
	for i: int in 8: await process_frame
	Input.action_press("ui_up")
	for f in 130:
		await physics_frame
		if f >= 85 and f <= 105:
			var line := "STOPWHAT f%d pos (%.3f, %.3f, %.3f) vel (%.3f, %.3f, %.3f) wall %s floor %s ncoll %d" % [
				f, p.global_position.x, p.global_position.y, p.global_position.z,
				p.velocity.x, p.velocity.y, p.velocity.z, str(p.is_on_wall()), str(p.is_on_floor()), p.get_slide_collision_count()]
			for k in p.get_slide_collision_count():
				var c: KinematicCollision3D = p.get_slide_collision(k)
				var o: Object = c.get_collider()
				line += " | %s at (%.3f, %.3f, %.3f) n (%.2f, %.2f, %.2f)" % [
					String((o as Node).name) if o is Node else "?", c.get_position().x, c.get_position().y, c.get_position().z,
					c.get_normal().x, c.get_normal().y, c.get_normal().z]
			print(line)
	Input.action_release("ui_up")
	quit(0)
