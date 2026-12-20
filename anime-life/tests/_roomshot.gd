# A ROOM MODEL ON ITS OWN, photographed from outside the box and from just inside the door, so a defect in the kit can be told
# apart from a defect in how the room is placed.
extends SceneTree

func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)

func _initialize() -> void:
	var path := OS.get_environment("AL_MODEL")
	if path == "": path = "res://assets/models/interiors_v3/interior_phone_v141.glb"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.09, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 1.2
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, -30, 0); sun.light_energy = 1.6
	root.add_child(sun)
	var node: Node3D = load(path).instantiate()
	root.add_child(node)
	var ab: AABB = AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		ab = b if first else ab.merge(b)
		first = false
	print("ROOMSHOT %s bounds lo=%s hi=%s" % [path, str(ab.position), str(ab.end)])
	var c: Vector3 = ab.get_center()
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 60.0
	# outside the box, from the corner
	cam.global_position = c + Vector3(ab.size.x * 0.9, ab.size.y * 0.7, ab.size.z * 1.4)
	cam.look_at(c, Vector3.UP); cam.current = true
	await _shot("/tmp/room_outside.png")
	# inside, at eye height, near the front wall looking across the room
	cam.global_position = Vector3(c.x, ab.position.y + 1.55, ab.position.z + 0.8)
	cam.look_at(Vector3(c.x, ab.position.y + 1.4, ab.end.z), Vector3.UP)
	await _shot("/tmp/room_inside.png")
	print("ROOMSHOT frames written")
	quit(0)
