extends SceneTree
# n49 top-down renders: TAG env; /downloads/n49top_<tag>_<name>.png
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "before"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.far = 600.0; cam.near = 1.0
	root.add_child(cam); cam.current = true
	var views := [["s2", Vector3(0, 0, 29), 90.0], ["s1", Vector3(14, 0, -65), 90.0], ["prison", Vector3(-30, 0, 200), 90.0], ["airport", Vector3(320, 0, 130), 220.0], ["av5", Vector3(0, 0, 100), 70.0], ["sjog", Vector3(13, 0, -32), 80.0]]
	for v in views:
		p.teleport(v[1] + Vector3(0, 0.1, 0))
		for i in 30: await physics_frame
		cam.size = v[2]
		cam.global_transform = Transform3D(Basis(Vector3(1, 0, 0), -PI / 2.0), v[1] + Vector3(0, 200, 0))
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/n49top_%s_%s.png" % [tag, v[0]])
	quit()
