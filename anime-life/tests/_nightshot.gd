# NIGHT LIGHTING: the same camera as the 13:00 frame, at 23:00 and at 13:00, so the night change can be seen against a day
# frame that must not move.
extends SceneTree
func _shoot(cam: Camera3D, path: String) -> void:
	for i: int in 2: await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	print("NIGHT shot err=%d %s" % [img.save_png(path), path])
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 120: await process_frame
	var p = m.player
	p.teleport(Vector3(8.6, 0.2, -4.0))
	for i: int in 6: await process_frame
	p.yaw = PI
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 60.0
	cam.global_position = Vector3(8.6, 1.9, -4.0)
	cam.look_at(Vector3(2.5, 1.4, -44.0), Vector3.UP)
	cam.current = true
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	# The harness hides every CanvasLayer so HUD text never lands in a lighting frame. AL_PERF puts the perf readout back.
	var perf: Node = null
	if OS.get_environment("AL_PERF") != "":
		for n in root.find_children("*", "CanvasLayer", true, false):
			if String(n.name) == "PerfOverlay": perf = n; (n as CanvasLayer).visible = true
	# ONE HOUR PER PROCESS: shooting 13:00 in the same run as 23:00 left the sky still carrying the night fog, which made
	# the day frame look changed when it was not. AL_HOUR picks the hour.
	var h := 23.0
	if OS.get_environment("AL_HOUR") != "": h = float(OS.get_environment("AL_HOUR"))
	m.daynight.hour = h
	for i: int in 60:
		m.daynight.hour = h
		await process_frame
	await _shoot(cam, "/tmp/night_%02d00.png" % int(h))
	quit(0)
