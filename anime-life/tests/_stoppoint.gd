# IS THERE A WALL WHERE THE BODY STOPPED? Standing two metres back along the same travel direction and looking the
# way the player was walking, at (270.543, -100.272) in the kit-0 room, org (271.5, 0, -101.5) yaw PI.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var doors: Array = m.get("doors")
	var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr)
	m.call("_enter_seamless", dr)
	for i: int in 6: await process_frame
	var p = m.player
	var fwd := Vector3(0.37, 0.0, -0.93).normalized()
	var stop := Vector3(270.543, 0.0, -100.272)
	p.teleport(stop - fwd * 2.0 + Vector3(0, 0.55, 0))
	p.yaw = -0.3736
	for i: int in 6: await process_frame
	await _shot("/downloads/stoppoint_kit0_v2.png")
	print("STOPPOINT camera at (%.3f, %.3f, %.3f) yaw -0.3736, looking at (%.3f, %.3f) in the room at org (271.5, 0, -101.5) yaw PI" % [p.global_position.x, p.global_position.y, p.global_position.z, stop.x, stop.z])
	quit(0)
