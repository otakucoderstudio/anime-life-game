# A ROOM WITH ITS LIGHTS ON AND THE SAME ROOM WITH THEM OFF, one run, one camera, plus the numbers for what moved.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 2: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _probe(m, k: String) -> void:
	var ret := Vector3(9.6, 0.1, -4.0)
	for d in m.doors:
		if String(d.get("kind", "")) == k and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade(k, ret)
	for i: int in 12: await process_frame
	var room = m.interior
	if room == null or room.switch_node == null: print("SWITCHSHOT %s no room or no switch" % k); m.exit_interior(); return
	# camera inside the room looking at its far wall, so the lamps' own light is what is being judged
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 65.0
	cam.global_position = room.global_transform * Vector3(0, 1.6, float(room._wall_inner_z) + 3.2)
	cam.look_at(room.global_transform * Vector3(0, 1.3, -float(room.hz) * 0.9), Vector3.UP)
	cam.current = true
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	for i: int in 12: await process_frame
	var e0 := 0.0
	for e in room.room_lights:
		var l := e[0] as OmniLight3D
		if l != null and is_instance_valid(l): e0 += l.light_energy
	await _shot("/tmp/sw_%s_on.png" % k)
	room.set_lights_on(false)
	for i: int in 6: await process_frame
	await _shot("/tmp/sw_%s_off.png" % k)
	print("SWITCHSHOT %s lamps=%d energy %.2f -> 0.00, switch at %s" % [k, room.room_lights.size(), e0, str(room.switch_pos)])
	room.set_lights_on(true)
	cam.queue_free()
	m.exit_interior()
	for i: int in 3: await process_frame
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	for k in ["cafe", "home"]: await _probe(m, k)
	quit(0)
