extends SceneTree
# 3/4 view of the parked player car. env OUT
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 5: await process_frame
	var cam: Camera3D = m.player.cam
	cam.top_level = true; cam.fov = 50
	cam.global_position = Vector3(8.0, 2.2, 42.5)
	cam.look_at(Vector3(5, 0.7, 39.5), Vector3.UP)
	m.player.set_physics_process(false)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
