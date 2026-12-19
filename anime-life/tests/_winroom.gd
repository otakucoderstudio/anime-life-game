# THE WINDOW SHUT STATE IN A ROOM THAT IS NOT THE CAFE. Stands the player at a window of the given room (AL_ROOM), reads
# the touch button, taps it, and measures the same camera before and after INSIDE one run - the only kind of pixel
# comparison that is evidence in this scene.
extends SceneTree
var cam_ref: Camera3D = null
func _shot(path: String) -> void:
	for i: int in 2: await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	print("WINROOM shot %s err=%d size=%s cam_current=%s" % [path, img.save_png(path), str(img.get_size()), str(root.get_viewport().get_camera_3d() == cam_ref)])
func _initialize() -> void:
	var k := OS.get_environment("AL_ROOM")
	if k == "": k = "apartment_a"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	m.enter(k, Vector3(9.6, 0.0, -4.0))
	for i: int in 25: await process_frame
	var room = m.interior
	if room == null: print("WINROOM %s NO ROOM" % k); quit(1); return
	var win: Array = []
	for h in room._holes:
		if absf((float(h[0]) + float(h[1])) * 0.5 - float(room.door_x)) > 1.0: win = h; break
	print("WINROOM %s holes=%d windows=%d panels=%d palette=%s glow=%s" % [k, room._holes.size(), room._holes.size() - 1, room._street_panels.size(), str(room.get_node_or_null("TexPalette") != null), str(room.get_node_or_null("TexGlow") != null)])
	if win.is_empty(): print("WINROOM %s no window" % k); quit(0); return
	var wx: float = (float(win[0]) + float(win[1])) * 0.5
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 60.0
	# LOOK AT THE PANE ITSELF, in world space. The room can be placed anywhere and turned, so a camera aimed with room-local
	# offsets is aimed at nothing - that is what produced a frame with no window in it. The pane's own world position is the
	# one point that is certainly the thing under test; where there is no pane, the opening's world centre is.
	var aim: Vector3 = room.global_transform * Vector3(wx, 1.4, float(win[3]))
	if not room._street_panels.is_empty():
		var p0 := room._street_panels[0] as MeshInstance3D
		if p0 != null: aim = p0.global_position
	# A PLAYER'S VIEW, NOT A MACRO SHOT: three metres back from the opening, at standing eye height, looking at it.
	cam.global_position = room.global_transform * Vector3(wx, 1.55, float(win[3]) + 3.0)
	cam.look_at(room.global_transform * Vector3(wx, 1.45, float(win[3])), Vector3.UP)
	cam.current = true
	cam_ref = cam
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	# THE BODY, NOT ONLY THE CAMERA: the prompt is a distance test on the player, so the player has to stand at the window.
	for i: int in 15:
		m.player.global_position = room.global_transform * Vector3(wx, 0.1, float(win[3]) + 0.9)
		m.player.velocity = Vector3.ZERO
		await process_frame
	m.player.global_position = room.global_transform * Vector3(wx, 0.1, float(win[3]) + 0.9)
	for i: int in 4: await process_frame
	print("WINROOM room_origin=%s yaw=%.3f win=%s cam=%s" % [str(room.global_position), room.global_rotation.y, str(win), str(cam.global_position)])
	for q in room._street_panels:
		var mq := q as MeshInstance3D
		print("WINROOM panel_pos=%s in_frustum=%s dist=%.2f" % [str(mq.global_position), str(cam.is_position_in_frustum(mq.global_position)), cam.global_position.distance_to(mq.global_position)])
	# WHAT IS ACTUALLY IN FRONT OF THE PANE. If the frame does not change when the pane goes dark, either the pane is not
	# being drawn where I think it is, or something is between the camera and it. A ray answers that and guessing does not.
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(cam.global_position, aim)
	var hit: Dictionary = space.intersect_ray(rq)
	print("WINROOM ray %s -> %s hit=%s" % [str(cam.global_position), str(aim), (String(hit.get("collider").name) + " at %.2f m" % cam.global_position.distance_to(hit.get("position"))) if not hit.is_empty() else "nothing"])
	if not room._street_panels.is_empty():
		var pm := room._street_panels[0] as MeshInstance3D
		if pm != null and pm.mesh != null:
			var ab: AABB = pm.mesh.get_aabb()
			print("WINROOM pane size=%s aabb_centre_local=%s" % [str(ab.size.snapped(Vector3(0.01,0.01,0.01))), str(ab.get_center().snapped(Vector3(0.01,0.01,0.01)))])
	print("WINROOM %s at window, shut=%s label=%s" % [k, str(room.windows_shut), String(m.player.touch.obtn.text)])
	for q in room._street_panels:
		var mi := q as MeshInstance3D
		var mat: Material = mi.material_override if mi != null else null
		print("WINROOM panel %s mat=%s alb=%s vis=%s" % [String(mi.name) if mi != null else "?", mat.get_class() if mat != null else "null", str((mat as StandardMaterial3D).albedo_color) if mat is StandardMaterial3D else "n/a", str(mi.visible) if mi != null else "?"])
	await _shot("/tmp/wr_open.png")
	m.player.touch._open = true
	for i: int in 8:
		m.player.global_position = room.global_transform * Vector3(wx, 0.1, float(win[3]) + 0.9)
		await process_frame
	print("WINROOM %s after tap, shut=%s label=%s" % [k, str(room.windows_shut), String(m.player.touch.obtn.text)])
	for q in room._street_panels:
		var mi2 := q as MeshInstance3D
		var mat2: Material = mi2.material_override if mi2 != null else null
		print("WINROOM panel_after alb=%s" % [str((mat2 as StandardMaterial3D).albedo_color) if mat2 is StandardMaterial3D else "n/a"])
	await _shot("/tmp/wr_shut.png")
	quit(0)
