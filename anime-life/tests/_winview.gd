# BEFORE AND AFTER, IN ONE RUN. The window as it is today (the door's photograph in every pane), then the same camera after
# each opening gets its own photograph taken from that opening. One run, so the two frames are the same moment.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 2: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var k := OS.get_environment("AL_ROOM")
	if k == "": k = "apartment_a"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ret := Vector3(9.6, 0.1, -4.0)
	for dr in m.doors:
		if String(dr.get("kind", "")) == k and dr.has("ret"):
			ret = Vector3(float(dr.ret[0]), float(dr.ret[1]), float(dr.ret[2])); break
	await m._enter_fade(k, ret)
	for i: int in 15: await process_frame
	var room = m.interior
	if room == null: print("WINVIEW %s NO ROOM" % k); quit(1); return
	var win: Array = []
	for h in room._holes:
		if absf((float(h[0]) + float(h[1])) * 0.5 - float(room.door_x)) > 1.0: win = h; break
	var wx: float = (float(win[0]) + float(win[1])) * 0.5
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 60.0
	cam.global_position = room.global_transform * Vector3(wx, 1.55, float(win[3]) + 3.0)
	cam.look_at(room.global_transform * Vector3(wx, 1.45, float(win[3])), Vector3.UP)
	cam.current = true
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	for i: int in 15: await process_frame
	print("WINVIEW %s panes=%d door_tex=%s" % [k, room._street_panels.size(), str(room.door_tex != null)])
	await _shot("/tmp/wv_before_%s.png" % k)
	# THE DISTRICT HAS TO BE STANDING for the capture, exactly as it is during a real entry (enter() hides it a few lines
	# after building the room, and the door photograph is taken before that). Showing it here reproduces the real moment.
	m.district.visible = true; m.far_field.visible = true
	for i: int in 3: await process_frame
	var t0: int = Time.get_ticks_msec()
	m._snap_window_views(k, room)
	print("WINVIEW %s snap took %d ms (measured again inside: %d ms)" % [k, Time.get_ticks_msec() - t0, m._win_view_ms])
	m.district.visible = false; m.far_field.visible = false
	for i: int in 6: await process_frame
	await _shot("/tmp/wv_after_%s.png" % k)
	quit(0)
