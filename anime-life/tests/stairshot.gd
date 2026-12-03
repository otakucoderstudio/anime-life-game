extends SceneTree
# house c stair shots: standing on the stair looking up, and on the second-floor slab looking down the well
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var p = m.player
	var cams := [["up", Vector3(-624.1, 1.7, -126.7), -PI / 2.0, 0.12], ["slab", Vector3(-620.2, 3.05, -126.7), PI / 2.0, -0.30]]
	for s in cams:
		p.teleport(s[1]); p.yaw = s[2]; p.pitch = s[3]
		for i in 6: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/stairc_%s.png" % s[0])
	quit()
