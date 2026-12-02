extends SceneTree
# phone shop interior renders: /downloads/ph_<tag>_<name>.png
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "x"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	m.enter("phone", Vector3(9, 0, 6))
	for i in 6: await process_frame
	var p = m.player; var o: Vector3 = m.interior.position
	var shots := [["a", Vector3(0, 1.6, -3.0), 0.0, -0.05], ["b", Vector3(0, 1.6, 3.0), 180.0, -0.05], ["c", Vector3(-3.5, 1.6, 0.0), 270.0, -0.1], ["d", Vector3(3.5, 1.6, 0.0), 90.0, -0.1]]
	for s in shots:
		p.teleport(o + s[1]); p.yaw = deg_to_rad(s[2]); p.pitch = s[3]
		for i in 3: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/ph_%s_%s.png" % [tag, s[0]])
	var cols := 0
	for c in m.interior.get_children(): if c is StaticBody3D: cols += 1
	print("PHONE solids=", cols, " spawn=", m.interior.spawn_point())
	quit()
