# ONE ROOM PER KIND, AND A STREET IN ITS DOORWAY. The resident goes in, then the player walks in after him: there must be
# one room, the resident must be in it, and the doorway must show the street rather than the no-picture shade.
extends SceneTree
func _shoot(cam: Camera3D, path: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	print("ROOM shot err=%d %s" % [img.save_png(path), path])
	RenderingServer.render_loop_enabled = false
func _initialize() -> void:
	var q = root.get_node_or_null("Quality")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 150: await physics_frame
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null: print("ROOM no Pedestrians"); quit(1); return
	q.people = 3
	m.daynight.hour = 8.0
	for i: int in 400:
		m.daynight.hour = 8.0
		await physics_frame
		if ped.peds.size() == 8: break
	var probe = null
	for p in ped.peds:
		if int(p.slot) == 5: probe = p
	if probe == null: print("ROOM slot 5 not on shift"); quit(1); return
	var waited := 0
	var lit := false
	while waited < 1800 and not bool(probe.get("inside", false)):
		m.daynight.hour = 8.0
		# the doorway photograph is a real offscreen render: with the render loop off it comes out black, which is an
		# artefact of this harness and not of the code. Turn the renderer on a few metres before the door.
		if not lit:
			var ch0: Node3D = probe.node
			if Vector2(ch0.global_position.x - 9.60, ch0.global_position.z + 15.02).length() < 3.0:
				RenderingServer.render_loop_enabled = true
				lit = true
		await physics_frame
		waited += 1
	print("ROOM resident inside=%s at frame %d" % [str(bool(probe.get("inside", false))), waited])
	# the room is built after the doorway photograph, which takes a few frames
	for i: int in 90: await process_frame
	var room = m.resident_rooms.get("cafe")
	if room == null: print("ROOM no room"); quit(1); return
	print("ROOM resident room %s at (%.2f, %.2f, %.2f), door_tex %s" % [String(room.kind), room.global_position.x, room.global_position.y, room.global_position.z, "set" if room.door_tex != null else "NULL"])
	print("ROOM doorway nodes: DoorView %s, DoorShade %s" % [str(room.find_child("DoorView", true, false) != null), str(room.find_child("DoorShade", true, false) != null)])
	# THE PLAYER WALKS IN AFTER HIM
	var rooms_before := 0
	for c in m.get_children():
		if str(c.get("kind")) == "cafe": rooms_before += 1
	var dr := {}
	for d in m.doors:
		if String(d.get("kind")) == "cafe": dr = d; break
	if dr.is_empty(): print("ROOM no cafe door record"); quit(1); return
	var ret := Vector3(float(dr.ret[0]), float(dr.ret[1]), float(dr.ret[2]))
	m.enter("cafe", ret)
	for i: int in 10: await process_frame
	var rooms_after := 0
	for c in m.get_children():
		if str(c.get("kind")) == "cafe": rooms_after += 1
	print("ROOM cafe rooms before the player entered %d, after %d; interior is the resident's room: %s" % [rooms_before, rooms_after, str(m.interior == room)])
	var names := []
	for c in room.get_children(): names.append(String(c.name))
	print("ROOM room children (%d): %s" % [names.size(), str(names.slice(0, 10))])
	# shoot from inside, looking at the doorway and the resident
	var sp: Vector3 = room.spawn_point()
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 60.0; cam.current = true
	cam.global_position = sp + Vector3(0.0, 1.55, 2.0)
	cam.look_at(Vector3(room.global_position.x, room.global_position.y + 1.0, room.global_position.z - 2.0), Vector3.UP)
	await _shoot(cam, "/tmp/resident_room.png")
	# THE PLAYER LEAVES: the resident's room and the resident must survive
	m.exit_interior()
	for i: int in 10: await process_frame
	print("ROOM after the player left: room valid %s, resident still a child %s" % [str(is_instance_valid(room)), str(room.get_child_count() > 0)])
	quit(0)
