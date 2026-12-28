# THE PICTURE NOBODY HAS TAKEN: the room standing inside the house, seen from the street through its own doorway.
# Rendered, not inferred. Camera is the player's own eye at the door of the kit-0 lot, org (271.5, 0, -101.5) yaw PI.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	var door := Vector3(269.96, 0.0, -99.09)
	# 1 from the street, 4.5 m out, looking at the door
	p.teleport(Vector3(269.96, 0.1, -94.6))
	var to: Vector3 = door - p.global_position
	p.yaw = atan2(-to.x, -to.z)
	for i: int in 10: await process_frame
	await _shot("/downloads/seam_1_street.png")
	print("ROOMSHOT 1 street at (%.2f, %.2f) yaw %.3f  inside='%s'  room=%s" % [p.global_position.x, p.global_position.z, p.yaw, m.inside_kind, str(m.interior)])
	# 2 walk in until the room exists
	Input.action_press("ui_up")
	var f := 0
	while f < 400 and m.interior == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 8: await process_frame
	print("ROOMSHOT 2 walked in %d frames, at (%.2f, %.2f) y %.3f  inside='%s'" % [f, p.global_position.x, p.global_position.z, p.global_position.y, m.inside_kind])
	await _shot("/downloads/seam_2_threshold.png")
	# 3 two metres further in, looking at the room
	p.teleport(Vector3(269.96, 0.6, -100.6))
	p.yaw = 0.0
	for i: int in 10: await process_frame
	await _shot("/downloads/seam_3_inside.png")
	print("ROOMSHOT 3 inside at (%.2f, %.2f) y %.3f  room at %s" % [p.global_position.x, p.global_position.z, p.global_position.y, str((m.interior as Node3D).global_position) if m.interior != null else "NONE"])
	quit(0)
