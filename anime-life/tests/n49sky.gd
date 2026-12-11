extends SceneTree
# looks straight up from points inside the S-jog tunnel and reports where sky shows through the roof
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	var out := []
	var x := 4.0
	while x <= 24.0:
		var z := -52.0
		while z <= -12.0:
			p.teleport(Vector3(x, -4.9, z)); p.yaw = 0.0; p.pitch = 1.45
			for i in 3: await physics_frame
			for i in 2: await process_frame
			var img := root.get_viewport().get_texture().get_image()
			var sky := 0; var tot := 0
			for yy in range(0, img.get_height(), 8):
				for xx in range(0, img.get_width(), 8):
					var c := img.get_pixel(xx, yy); tot += 1
					if c.b > 0.85 and c.r > 0.70 and c.g > 0.78 and c.b - c.r > 0.05: sky += 1
			if sky > 0: print("SKY x=%.0f z=%.0f frac=%.3f" % [x, z, float(sky) / tot])
			z += 3.0
		x += 2.0
	print("SKYDONE")
	quit()
