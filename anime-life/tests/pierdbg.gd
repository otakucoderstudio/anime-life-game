extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	var p = m.player
	p.teleport(Vector3(-77.5, 0.1, -170))
	for _i in 4: await physics_frame
	var fell := false
	for f in 1500:
		var d: Vector3 = Vector3(-77.5, 0, -262) - p.global_position
		p.yaw = atan2(-d.x, -d.z); Input.action_press("ui_up"); await physics_frame
		if f % 30 == 0 and p.global_position.z < -222 and not fell: print("POS ", f, p.global_position)
		if p.global_position.y < -1 and not fell:
			fell = true; print("FELL at ", p.global_position)
		if false:
			for i in p.get_slide_collision_count():
				var c = p.get_slide_collision(i); print("COL f=", f, " pos=", p.global_position, " at=", c.get_position(), " n=", c.get_normal(), " obj=", c.get_collider())
	quit()
