# THE ROOM WITH ITS WINDOWS OPEN AND SHUT. Same camera, same room, one call between the two frames.
extends SceneTree
func _shoot(path: String) -> void:
	for i: int in 2: await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	print("WSHOT err=%d %s" % [img.save_png(path), path])
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 120: await process_frame
	m.enter("cafe", Vector3(9.6, 0.0, -4.0))
	for i: int in 60: await process_frame
	var room = m.interior
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 60.0
	cam.global_position = room.global_position + Vector3(0.0, 1.6, 2.2)
	cam.look_at(room.global_position + Vector3(0.0, 1.3, -3.2), Vector3.UP)
	cam.current = true
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	for i: int in 20: await process_frame
	print("WSHOT panels=%d shut=%s" % [room._street_panels.size(), str(room.windows_shut)])
	var tot := 0.0
	for pair in room.room_lights:
		var l = pair[0]
		if l != null and is_instance_valid(l):
			tot += float((l as Light3D).light_energy)
			print("WSHOT lamp base=%.3f range=%.2f at %s" % [float(pair[1]), (l as Light3D).omni_range, str((l as Node3D).global_position - room.global_position)])
	print("WSHOT lamps=%d total_energy=%.3f" % [room.room_lights.size(), tot])
	await _shoot("/tmp/win_open.png")
	room.set_windows_shut(true)
	for i: int in 20: await process_frame
	await _shoot("/tmp/win_shut.png")
	quit(0)
