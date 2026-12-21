# THE EAST TOWN STREET FROM A PLAYER'S EYE. Stand on the district side of the seam at the lane, look east, then walk in and look
# again, then stand inside the house the walk reaches.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var m = load("/root/../world/main.tscn" if false else "res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	p.teleport(Vector3(240.0, 0.1, -96.0)); p.yaw = atan2(-1.0, 0.0)
	for i: int in 10: await process_frame
	await _shot("/tmp/east_street.png")
	print("EASTSHOT street at (%.1f, %.1f) yaw %.2f" % [p.global_position.x, p.global_position.z, p.yaw])
	Input.action_press("ui_up")
	var f := 0
	while f < 200 and p.global_position.x < 250.0:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 6: await process_frame
	await _shot("/tmp/east_street_in.png")
	print("EASTSHOT walked to (%.1f, %.1f) in %d frames" % [p.global_position.x, p.global_position.z, f])
	var door := Vector3(257.5, 0.0, -99.09)
	var to: Vector3 = door - p.global_position
	p.yaw = atan2(-to.x, -to.z)
	for i: int in 4: await process_frame
	Input.action_press("ui_up")
	var g := 0
	while g < 200 and m.interior == null:
		await physics_frame
		g += 1
	Input.action_release("ui_up")
	for i: int in 8: await process_frame
	await _shot("/tmp/east_inside.png")
	print("EASTSHOT inside='%s' after %d frames" % [m.inside_kind, g])
	quit(0)
