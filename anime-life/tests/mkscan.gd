extends SceneTree
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	var d = m.get_node_or_null("District")
	var mm: Mesh = d.get_node_or_null("Sidewalks").mesh
	var arr = mm.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var covers: Array = []
	var grates: Array = []
	var i := 0
	while i < vs.size():
		var c: Color = cs[i]
		if absf(c.r - 0.44) < 0.01 and absf(c.g - 0.42) < 0.01: covers.append(vs[i])
		elif absf(c.r - 0.20) < 0.01 and absf(c.g - 0.20) < 0.01: grates.append(vs[i])
		i += 1
	print("COVERS verts %d" % covers.size())
	print("GRATES verts %d" % grates.size())
	if covers.size() > 0:
		print("first cover at %s" % [covers[0]])
		var p: Vector3 = covers[0]
		var dn = m.daynight
		dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
		for ch in m.get_children():
			if ch is CanvasLayer: ch.visible = false
		for ci in m.find_children("*", "CanvasItem", true, false): ci.visible = false
		m.player.set_process(false); m.player.set_physics_process(false)
		var cam := Camera3D.new(); m.add_child(cam); cam.fov = 50.0; cam.current = true
		cam.global_position = p + Vector3(2.2, 1.9, 2.6); cam.look_at(p, Vector3.UP)
		for i2 in 6: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/mk_lid.png")
		print("MK lid saved")
	quit()
