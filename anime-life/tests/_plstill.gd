extends SceneTree
# SCRATCH: does the marker actually read in a frame? Builds the same placeholder room and photographs the front wall.
func _initialize() -> void:
	root.size = Vector2i(960, 540)
	var sh = load("res://world/shells.gd").new()
	var e := {"layout": "small_shop", "shell": "tower_g_14m_v1_4", "palette": 0,
		"asset": "res://assets/models/shells/does_not_exist.glb", "l": {"id": "G3", "height": 14.0}}
	var it = load("res://world/interior.gd").new()
	root.add_child(it)
	it.build("small_shop", sh.spec_for(e), {})
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.6, -1.30); cam.rotation_degrees = Vector3(0, 180, 0); cam.fov = 70
	root.add_child(cam); cam.current = true
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); sun.light_energy = 1.2
	root.add_child(sun)
	var env := WorldEnvironment.new(); var e2 := Environment.new()
	e2.background_mode = Environment.BG_COLOR; e2.background_color = Color(0.1, 0.1, 0.12)
	e2.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e2.ambient_light_color = Color(0.5, 0.5, 0.55)
	e2.ambient_light_energy = 0.6; env.environment = e2; root.add_child(env)
	for i: int in 5: await process_frame
	var img: Image = root.get_texture().get_image()
	img.save_png("/tmp/pl_loud.png")
	print("PLSTILL saved %s %dx%d" % ["/tmp/pl_loud.png", img.get_width(), img.get_height()])
	quit(0)
