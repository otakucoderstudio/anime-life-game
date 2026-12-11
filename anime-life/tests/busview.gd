extends SceneTree
# BUSVIEW: res path glb, CAM="x,y,z", LOOK="x,y,z", OUT tag, DOOR=1 plays doors_open, SCALE
func _v(s: String) -> Vector3:
	var p := s.split(","); return Vector3(float(p[0]), float(p[1]), float(p[2]))
func _initialize():
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.62, 0.78, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.85, 0.87, 0.95); env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 150, 0); sun.light_energy = 0.9; root.add_child(sun)
	var inst: Node3D = load(OS.get_environment("GLB")).instantiate(); root.add_child(inst)
	if OS.get_environment("DOOR") != "":
		for ap in inst.find_children("*", "AnimationPlayer", true, false):
			(ap as AnimationPlayer).play("doors_open"); (ap as AnimationPlayer).seek(2.0, true)
	var cam := Camera3D.new(); cam.fov = float(OS.get_environment("FOV")) if OS.get_environment("FOV") != "" else 50.0; root.add_child(cam)
	cam.look_at_from_position(_v(OS.get_environment("CAM")), _v(OS.get_environment("LOOK")), Vector3.UP)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/al_%s.png" % OS.get_environment("TAG"))
	quit()
