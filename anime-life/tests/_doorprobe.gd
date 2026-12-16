# ONE RESIDENT, ONE DOOR. Runs the street at 08:00, waits for slot 5 to reach the cafe's landing waypoint, shoots the
# street as it arrives and then the room it is inside a frame later.
extends SceneTree
func _shoot(cam: Camera3D, path: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	print("DOOR shot err=%d %s" % [img.save_png(path), path])
	RenderingServer.render_loop_enabled = false
func _initialize() -> void:
	var q = root.get_node_or_null("Quality")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 150: await physics_frame
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null: print("DOOR no Pedestrians"); quit(1); return
	q.people = 3
	m.daynight.hour = 8.0
	for i: int in 400:
		m.daynight.hour = 8.0
		await physics_frame
		if ped.peds.size() == 8: break
	var probe = null
	for p in ped.peds:
		if int(p.slot) == 5: probe = p
	if probe == null: print("DOOR slot 5 is not on shift"); quit(1); return
	print("DOOR slot 5 spawned, model %s, live %d" % [String(probe.model), ped.peds.size()])
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 60.0
	cam.current = true
	var landing := Vector3(9.60, 0.35, -15.02)
	var waited := 0
	var shot_done := false
	while waited < 1800 and not bool(probe.get("inside", false)):
		m.daynight.hour = 8.0
		await physics_frame
		waited += 1
		var ch: Node3D = probe.node
		var d: float = Vector2(ch.global_position.x - landing.x, ch.global_position.z - landing.z).length()
		if d < 1.6 and waited > 1 and not shot_done:
			shot_done = true
			cam.global_position = Vector3(4.6, 1.9, -11.0)
			cam.look_at(Vector3(9.72, 1.1, -15.02), Vector3.UP)
			print("DOOR slot 5 is %.2f m from the landing at (%.2f, %.2f) after %d frames" % [d, ch.global_position.x, ch.global_position.z, waited])
			await _shoot(cam, "/tmp/door_street.png")
			continue
	print("DOOR inside=%s after %d frames" % [str(bool(probe.get("inside", false))), waited])
	var room = m.resident_rooms.get("cafe")
	if room == null: print("DOOR no room was built"); quit(1); return
	var sp: Vector3 = room.spawn_point()
	cam.global_position = sp + Vector3(0.0, 1.6, 2.2)
	cam.look_at(sp + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	print("DOOR room %s at (%.2f, %.2f, %.2f), resident spawn (%.2f, %.2f, %.2f)" % [String(room.kind), room.global_position.x, room.global_position.y, room.global_position.z, sp.x, sp.y, sp.z])
	await _shoot(cam, "/tmp/door_inside.png")
	quit(0)
