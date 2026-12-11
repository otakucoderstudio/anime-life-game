extends SceneTree
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 25: await process_frame
	m.player.teleport(Vector3(0, 0.1, -12))
	for i in 10: await process_frame
	var nm := OS.get_environment("AL_SHOT")
	if nm == "": nm = "safe_x"
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/%s.png" % nm)
	print("saved ", nm)
	quit()
