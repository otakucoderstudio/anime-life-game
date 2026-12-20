# WHAT THE DEVICE ACTUALLY SHOWS. Loads a phone model straight out of the catalogue and photographs it from the front and from
# three-quarters, so a description in data/phones_catalog.json can be checked against the thing the player sees.
extends SceneTree

func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)

func _initialize() -> void:
	var id := OS.get_environment("AL_PHONE")
	if id == "": id = "phone_11"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.11, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0); sun.light_energy = 1.8
	root.add_child(sun)
	var ps = load("res://assets/phones/models/%s.glb" % id)
	if ps == null:
		print("PHONESHOT no model for %s" % id); quit(1); return
	var node = ps.instantiate(); root.add_child(node)
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 32.0
	cam.global_position = Vector3(0, 0, 0.32); cam.look_at(Vector3.ZERO, Vector3.UP); cam.current = true
	await _shot("/tmp/phone_%s_front.png" % id)
	# three-quarters from below the middle, where a keypad or a hinge would be
	cam.global_position = Vector3(0.085, -0.045, 0.15); cam.look_at(Vector3(0, -0.02, 0), Vector3.UP)
	await _shot("/tmp/phone_%s_3q.png" % id)
	print("PHONESHOT %s front and 3q written" % id)
	quit(0)
