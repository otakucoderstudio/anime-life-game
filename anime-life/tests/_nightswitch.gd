# THE SWITCH AT NIGHT. Same room, same camera, lights on and off, and the light numbers printed so the frame means something.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 2: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _probe(m, k: String, tag: String) -> void:
	var ret := Vector3(9.6, 0.1, -4.0)
	for d in m.doors:
		if String(d.get("kind", "")) == k and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade(k, ret)
	for i: int in 12: await process_frame
	var room = m.interior
	if room == null or room.switch_node == null: print("NSW %s no switch" % k); m.exit_interior(); return
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 65.0
	# LOOK AT WHERE THE LAMPS ARE, not at the far wall. The first pass at 13:00 pointed at a wall the lamps do not reach, so
	# it measured the ambient and called the switch quiet. This aims at the room's own first lamp.
	var lamp: Vector3 = Vector3(0, 1.3, -float(room.hz) * 0.9)
	if not room.room_lights.is_empty():
		var l0 := room.room_lights[0][0] as Node3D
		if l0 != null: lamp = room.to_local(l0.global_position)
	cam.global_position = room.global_transform * Vector3(lamp.x, 1.55, lamp.z + 2.6)
	cam.look_at(room.global_transform * Vector3(lamp.x, lamp.y - 0.15, lamp.z), Vector3.UP)
	cam.current = true
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	for i: int in 12: await process_frame
	var dl: float = 1.0
	if m.daynight != null and m.daynight.get("daylight") != null: dl = float(m.daynight.daylight)
	var amb: float = m.env.ambient_light_energy
	var sun: float = m.sun.light_energy
	var lamps := 0.0
	for e in room.room_lights:
		var l := e[0] as OmniLight3D
		if l != null and is_instance_valid(l): lamps += l.light_energy
	await _shot("/tmp/ns_%s_%s_on.png" % [k, tag])
	room.set_lights_on(false)
	for i: int in 6: await process_frame
	await _shot("/tmp/ns_%s_%s_off.png" % [k, tag])
	print("NSW %-5s %-5s daylight %.3f ambient %.4f sun %.3f lamps %.2f -> 0.00" % [k, tag, dl, amb, sun, lamps])
	room.set_lights_on(true)
	cam.queue_free()
	m.exit_interior()
	for i: int in 3: await process_frame
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	for k in ["home", "cafe"]: await _probe(m, k, "h%s" % OS.get_environment("AL_HOUR"))
	quit(0)
