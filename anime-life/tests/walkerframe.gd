extends SceneTree
# THE WALKER BUBBLE, from both sides of the street. A walker's label inherits the body's rotation, so the frame that
# matters is the one where the camera is on the opposite side of the body: that is the side that used to read mirrored.
# Third shot keeps the label on the body's own rotation (no face call) as the control, so the difference is visible.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 30: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null or ped.peds.is_empty():
		print("WALKER no pedestrians"); quit(); return
	var p: Dictionary = ped.peds[0]
	var body: Node3D = p.node
	var pl = m.player
	pl.set_process(false); pl.set_physics_process(false)
	ped.set_physics_process(false)
	# stand the walker on open pavement near the player's spawn, then hold it there
	var base: Vector3 = pl.global_position + Vector3(2.2, 0.0, -2.2)
	body.global_position = Vector3(base.x, body.global_position.y, base.z)
	for i in 10: await process_frame
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 60.0
	var txt: String = ped._line(p)
	print("WALKER line=%s body_yaw=%.1f" % [txt, rad_to_deg(body.global_rotation.y)])
	var bubble_pt: Vector3 = body.global_position + Vector3(0.0, 2.05, 0.0)
	# shot 1 and 2: player on one side, then the other, label faced at the player each time
	var offs := [Vector3(-3.4, 0.0, 2.6), Vector3(-2.6, 0.0, -3.4), Vector3(3.4, 0.0, 2.6)]
	var si := 0
	for off in offs:
		si += 1
		pl.global_position = body.global_position + off
		for i in 3: await process_frame
		ped._say(p, txt)
		for i in 3: await process_frame
		cam.global_position = pl.global_position + Vector3(0.0, 1.62, 0.0)
		cam.look_at(bubble_pt, Vector3.UP)
		cam.current = true
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/al/scratch_png/walker_v%d.png" % si)
	# shot 3: the control - label left on the body's own rotation, from the side that used to mirror
	ped._say(p, txt)
	var b: Label3D = p.bubble
	b.global_rotation = Vector3(0.0, body.global_rotation.y, 0.0)
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/scratch_png/walker_noface.png")
	print("WALKER shots done bubble_visible=%s" % str(b.visible))
	quit()
