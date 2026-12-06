extends SceneTree
# One before/after pair of a resident on the pavement, knocked down by a sprinting player, from the player's own eye.
# Same camera position and yaw for both frames, so the only difference is the body.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/knockshot.gd
var m
var peds_node
var ch

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	root.get_node("Quality").perf_overlay = false
	for n in m.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	for n in m.find_children("*", "Control", true, false): (n as Control).visible = false
	for i in 40: await physics_frame
	peds_node = m.get_node_or_null("Pedestrians")
	if peds_node == null or peds_node.peds.is_empty():
		print("NO PEDS"); quit(); return
	ch = peds_node.peds[0].node
	var pl = m.player
	# stand two metres off, looking at the resident
	pl.global_position = ch.global_position + Vector3(1.6, 0.0, 1.6)
	var look: Vector3 = ch.global_position - pl.global_position
	pl.set("yaw", atan2(-look.x, -look.z))
	pl.set("_h", Vector2.ZERO)
	for i in 6: await physics_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("res://knock_before.png")
	# sprint into them: hold the player next to the resident with sprint speed for a few frames so the walk loop sees it
	# the player is solid to people (0.675 m), so a real sprint is held at about that distance: stand there and hand the
	# tick the sprint speed the loop would read, rather than trying to drive the player through somebody
	pl.global_position = ch.global_position + Vector3(0.50, 0.0, 0.50)
	pl.set("_h", Vector2(8.0, 8.0))
	print("knocked down=", peds_node._knock_tick(peds_node.peds[0], ch, 0.016))
	# step back to the camera position and let the body fall
	for i in 80:
		pl.global_position = ch.global_position + Vector3(1.6, 0.0, 1.6)
		pl.set("_h", Vector2.ZERO)
		await physics_frame
	for i in 6: await physics_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("res://knock_after.png")
	print("after: down=", peds_node.peds[0].rd.is_down())
	quit()
