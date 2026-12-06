extends SceneTree
# Every room, built straight from its spec at a fixed spot: is the street picture actually visible in the doorway? Measured,
# not eyeballed: the picture is rendered once shown and once hidden, and the pixels that change are the picture you can see.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	var tex: Texture2D = ImageTexture.create_from_image(Image.load_from_file("/tmp/al/anime-life/dvtex_inf3_f_grey_unfinished.png"))
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 70.0; cam.current = true
	var kinds: Array = m.interior_specs.keys(); kinds.sort()
	for kind in kinds:
		var spec: Dictionary = m.interior_specs[kind]
		var ins = load("res://world/interior.gd").new()
		ins.door_tex = tex
		root.add_child(ins)
		ins.global_position = Vector3(0, 0, -400)
		ins.build(kind, spec, {})
		var dx := float(spec.get("door_x", 0.0)); var hz := float(spec.get("hz", 3.0))
		var ip: Vector3 = ins.global_position
		cam.global_position = Vector3(ip.x + dx, 1.6, ip.z - hz + 3.2)
		cam.look_at(Vector3(ip.x + dx, 1.2, ip.z - hz), Vector3.UP)
		for i2 in 3: await process_frame
		await RenderingServer.frame_post_draw
		var a: Image = root.get_viewport().get_texture().get_image()
		var dvs: Array = ins.find_children("DoorView", "MeshInstance3D", true, false)
		for n in dvs: n.visible = false
		for i3 in 3: await process_frame
		await RenderingServer.frame_post_draw
		var b: Image = root.get_viewport().get_texture().get_image()
		var npx := 0; var x0 := 9999; var x1 := -1; var y0 := 9999; var y1 := -1
		for y in range(0, a.get_height(), 3):
			for x in range(0, a.get_width(), 3):
				var p1 := a.get_pixel(x, y); var p2 := b.get_pixel(x, y)
				if absf(p1.r - p2.r) + absf(p1.g - p2.g) + absf(p1.b - p2.b) > 0.02:
					npx += 1; x0 = mini(x0, x); x1 = maxi(x1, x); y0 = mini(y0, y); y1 = maxi(y1, y)
		print("FRAME %s pictures=%d visible=%d bbox=(%d,%d)-(%d,%d)" % [kind, dvs.size(), npx, x0, y0, x1, y1])
		a.save_png("/tmp/al/anime-life/af_%s.png" % kind)
		ins.queue_free()
	quit()
