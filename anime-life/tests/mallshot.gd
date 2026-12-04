extends SceneTree
# mall frontage + atrium from fixed spots. env TAG names the files.
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "x"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var p = m.player
	var spots := [["front", Vector3(146.0, 1.7, -38.0), 0.0, 0.02], ["atrium", Vector3(146.0, 1.0, -53.0), 0.0, 0.05], ["stair", Vector3(146.0, 1.0, -58.0), PI, 0.0]]
	for s in spots:
		p.teleport(s[1]); p.yaw = s[2]; p.pitch = s[3]
		for i in 8: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/mall_%s_%s.png" % [tag, s[0]])
		print("MS ", tag, " ", s[0], " at ", p.global_position)
	quit()
