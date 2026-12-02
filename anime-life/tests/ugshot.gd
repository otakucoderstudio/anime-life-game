extends SceneTree
# perspective shots of the Av5 underpass east stair. env OUT prefix
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	if OS.get_environment("HIDE") != "": m.get_node("FarField/" + OS.get_environment("HIDE")).visible = false
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.far = 600.0; cam.fov = 60
	m.player.set_physics_process(false)
	var shots := {"a": [Vector3(15.0, 1.2, 109.0), Vector3(14.0, -1.5, 109.0)], "b": [Vector3(13.0, -1.5, 109.0), Vector3(17.0, 0.0, 109.0)], "c": [Vector3(15, 1.7, 104), Vector3(14.0, -1.0, 109.0)]}
	for k in shots:
		cam.global_position = shots[k][0]; cam.look_at(shots[k][1], Vector3.UP)
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + k + ".png")
	quit()
