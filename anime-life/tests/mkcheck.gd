extends SceneTree
# Close look at the kerb lane ironwork and the new crossing bars, plus the vertex cost of the two meshes.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 30: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in m.find_children("*", "CanvasItem", true, false): ci.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	var d = m.get_node_or_null("District")
	if d != null:
		for nm in ["Markings", "Sidewalks", "Asphalt"]:
			var mi = d.get_node_or_null(nm)
			if mi != null and mi.mesh != null:
				var mm: Mesh = mi.mesh
				var tris := 0
				for s in mm.get_surface_count():
					var idx = mm.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
					tris += ((idx.size() if idx != null else mm.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size()) / 3)
				print("MESH %s tris %d surf %d" % [nm, tris, mm.get_surface_count()])
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 55.0; cam.current = true
	cam.global_position = Vector3(4.6, 2.4, 4.0); cam.look_at(Vector3(3.2, 0.0, -14.0), Vector3.UP)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/mk_iron.png")
	print("MK iron saved")
	quit()
