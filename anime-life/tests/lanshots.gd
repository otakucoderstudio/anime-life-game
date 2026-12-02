extends SceneTree
# lantern renders: /downloads/ln_<tag>_<name>.png ; shots from env SHOTS="name,x,y,z,yawdeg,pitch;..."
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "before"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	for s in OS.get_environment("SHOTS").split(";"):
		var a := s.split(",")
		p.teleport(Vector3(float(a[1]), float(a[2]), float(a[3]))); p.yaw = deg_to_rad(float(a[4])); p.pitch = float(a[5])
		for i in 3: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/ln_%s_%s.png" % [tag, a[0]])
	quit()
