# WHAT THE EAGER FLOOR COSTS, on the shipped scene.
#   xvfb-run -a godot --path . --fixed-fps 60 -s tests/_cost.gd
# Three numbers: the world's own build (instantiate + first physics), the first frame, and the first 30 frames. Also the
# eager floor's node count and whether it draws anything, and a still of the doorway from the street.
extends SceneTree
func _initialize() -> void:
	var t0 := Time.get_ticks_usec()
	var m = load("res://world/main.tscn").instantiate()
	var t1 := Time.get_ticks_usec()
	root.add_child(m)
	var t2 := Time.get_ticks_usec()
	await process_frame
	var t3 := Time.get_ticks_usec()
	for i: int in 30: await process_frame
	var t4 := Time.get_ticks_usec()
	print("COST instantiate %.0f ms, add_child %.0f ms, first frame %.0f ms, next 30 frames %.0f ms" % [(t1-t0)/1000.0, (t2-t1)/1000.0, (t3-t2)/1000.0, (t4-t3)/1000.0])
	var floors: Array = root.find_children("EagerFloor_*", "StaticBody3D", true, false)
	var draws := 0
	for f in floors:
		draws += (f as Node).find_children("*", "MeshInstance3D", true, false).size()
	print("COST eager floors %d lots %s, mesh instances inside them %d" % [floors.size(), str(floors.map(func(f): return String((f as Node).name))), draws])
	# the doorway from the street: the player's own eye height, 3 m out, looking at the door
	var dr := {}
	for d in m.doors:
		if bool(d.get("seamless", false)): dr = d; break
	if not dr.is_empty():
		var p = m.player
		var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
		var ret := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
		var dir: Vector3 = (door - ret).normalized()
		p.teleport(door - dir * 3.0)
		for i: int in 20: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img != null:
			img.save_png("/tmp/street_doorway.png")
			print("COST still saved /tmp/street_doorway.png %dx%d" % [img.get_width(), img.get_height()])
	quit(0)
