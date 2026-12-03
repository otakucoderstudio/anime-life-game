extends SceneTree
# Shots: the set on the ramp (pitch visible) and the player riding inside a car while the train runs.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var t = m.train
	var p = m.player
	t.set_process(false); t.set_physics_process(false)
	var cam: Camera3D = p.cam
	cam.top_level = true
	p.set_physics_process(false)

	# 1. the set on the ramp, seen from the side
	t.dir = 1.0; t.z = 74.0; t._place()
	for i in 6: await process_frame
	cam.fov = 55.0
	cam.global_position = Vector3(0.0, -3.4, 30.0)
	cam.look_at(Vector3(0.0, -3.2, 62.0), Vector3.UP)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/train_slope.png")
	print("XX shot slope")

	# 2. riding: player inside a car, train running, camera just behind their shoulder
	t.dir = -1.0; t.z = 40.0; t._place()
	for i in 4: await physics_frame
	var car: Node3D = t._cars[1]
	p.teleport(car.global_position + Vector3(0.0, 1.75, 2.0))
	for i in 6: await physics_frame
	for i in 60:
		t.step(1.0 / 60.0)
		await physics_frame
	cam.fov = 62.0
	cam.global_position = p.global_position + Vector3(0.0, 1.35, 3.6)
	cam.look_at(p.global_position + Vector3(0.0, 1.0, -8.0), Vector3.UP)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/train_ride.png")
	print("XX shot ride riding=", t.is_riding(), " pz=", p.global_position.z, " tz=", t.z)
	quit()
