extends SceneTree
# n49 before/after renders: /downloads/n49_<tag>_<name>.png ; TAG env var picks the tag
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "before"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var shots := [
		["s2_entry", Vector3(3.0, 0.1, 10.0), 180.0, -0.2],
		["s2_entry_side", Vector3(14.0, 0.1, 23.6), 90.0, -0.15],
		["s2_entry_far", Vector3(0.0, 0.1, -10.0), 180.0, -0.1]]
	for s in shots:
		p.teleport(s[1]); p.yaw = deg_to_rad(s[2]); p.pitch = s[3]
		for i in 40: await physics_frame
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/n49_%s_%s.png" % [tag, s[0]])
	quit()
