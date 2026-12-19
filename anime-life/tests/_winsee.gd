# CAN THE PLAYER SEE THE STREET THROUGH THIS WINDOW? Camera-independent: shoot the same view with the street panel in place
# and with it hidden, inside one run. If hiding the pane changes nothing, the pane is not visible from inside the room and
# the window is not showing the street to anyone - whatever the code thinks it is doing.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 2: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _probe(m, k: String) -> void:
	# THROUGH THE DOOR, NOT BY TELEPORT. The street picture in a window is a photograph taken from that room's own door at
	# the moment of entry; enter() called directly reuses whatever photograph the game happens to hold, so a room built
	# that way shows another building's street or none. This uses the real entry path.
	var ret := Vector3(9.6, 0.1, -4.0)
	for dr in m.doors:
		if String(dr.get("kind", "")) == k and dr.has("ret"):
			ret = Vector3(float(dr.ret[0]), float(dr.ret[1]), float(dr.ret[2])); break
	await m._enter_fade(k, ret)
	for i: int in 12: await process_frame
	var room = m.interior
	if room == null or room._street_panels.is_empty(): print("WINSEE %s no room or no panels" % k); return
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
	await _shot("/tmp/see_%s_on.png" % k)
	for q in room._street_panels:
		var mi := q as MeshInstance3D
		if mi != null: mi.visible = false
	for i: int in 4: await process_frame
	await _shot("/tmp/see_%s_off.png" % k)
	for q in room._street_panels:
		var mi := q as MeshInstance3D
		if mi != null: mi.visible = true
	print("WINSEE %s panels=%d shot on/off" % [k, room._street_panels.size()])
	m.exit_interior()
	for i: int in 4: await process_frame
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var list := OS.get_environment("AL_ROOMS")
	var rooms: Array = list.split(",") if list != "" else ["cafe", "apartment_a", "bakery"]
	for k in rooms:
		await _probe(m, k)
	quit(0)
