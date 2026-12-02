extends SceneTree
# n49 before/after renders: /downloads/n49_<tag>_<name>.png ; TAG env var picks the tag
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "before"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [["tl1", Vector3(0.0, 9.0, -14.0), 0.0, 0.3], ["tl2", Vector3(0.0, 9.0, -60.0), 180.0, 0.3]]
	for s in shots:
		p.teleport(s[1]); p.yaw = deg_to_rad(s[2]); p.pitch = s[3]
		for i in 40: await physics_frame
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/n49_%s_%s.png" % [tag, s[0]])
	quit()
