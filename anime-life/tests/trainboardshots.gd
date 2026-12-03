extends SceneTree
# Shots for the boarding fix at the S2 deck: the platform side of the set with its doorways, the aisle the player
# can now walk down, and the Get off prompt at a doorway. Desktop render, not phone-tested.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var t = m.train
	var p = m.player
	var cam: Camera3D = p.cam
	cam.top_level = true
	t.dir = -1.0
	t.z = t.stop_z_for(-1.0)
	t._armed = false
	t.dwell = 0.0
	t._seq = []
	t.phase = "wait"
	t.service_brake = true
	t._place()
	t._set_doors(true)
	for i in 4: await physics_frame
	var car: Node3D = t._cars[3]
	var cp: Vector3 = car.global_position
	var door_z: float = cp.z - 2.37
	var floor_y: float = cp.y + 1.10
	# 1. the platform side of the set, the open doorways along it
	p.set_physics_process(false)
	cam.fov = 58.0
	cam.global_position = Vector3(-5.2, floor_y + 2.2, door_z + 9.0)
	cam.look_at(Vector3(-1.4, floor_y + 1.2, door_z - 1.0), Vector3.UP)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/board_1_platform.png")
	print("XX shot platform")
	# 2. board through the open doorway, then look down the aisle
	p.teleport(Vector3(-3.4, floor_y + 0.01, door_z)); p.yaw = -PI / 2.0
	p.set_physics_process(true)
	for i in 4: await physics_frame
	Input.action_press("ui_up")
	for i in 40: await physics_frame
	Input.action_release("ui_up")
	p.yaw = 0.0
	for i in 3: await physics_frame
	p.set_physics_process(false)
	cam.fov = 62.0
	cam.global_position = p.global_position + Vector3(0.0, 1.45, 2.6)
	cam.look_at(p.global_position + Vector3(0.0, 1.1, -6.0), Vector3.UP)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/board_2_aisle.png")
	print("XX shot aisle ride=%s x=%.2f z=%.2f" % [str(t.is_riding()), p.global_position.x, p.global_position.z])
	# 3. standing at a doorway inside, with the Get off prompt
	p.set_physics_process(true)
	p.yaw = PI / 2.0
	for i in 2: await physics_frame
	Input.action_press("ui_up")
	for i in 12: await physics_frame
	Input.action_release("ui_up")
	for i in 4: await physics_frame
	p.set_physics_process(false)
	cam.fov = 62.0
	cam.global_position = p.global_position + Vector3(1.6, 1.5, 1.4)
	cam.look_at(Vector3(-1.4, floor_y + 1.2, door_z), Vector3.UP)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/board_3_getoff.png")
	print("XX shot getoff ride=%s x=%.2f" % [str(t.is_riding()), p.global_position.x])
	quit()
