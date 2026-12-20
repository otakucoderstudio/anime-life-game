# THE SAME BUBBLE, TWICE IN ONE RUN. The shop clerk's line came out with its letters in reverse on the frame where the player
# walks in, and correctly on a later frame. This photographs the same label before and after a rebuild, with the label's own
# basis printed each time, so the cause is a measurement and not a story.
extends SceneTree

func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)

func _report(tag: String, lb: Label3D, cam: Camera3D) -> void:
	var b: Basis = lb.global_basis
	var fwd_label: Vector3 = b.z                       # the face the text is drawn on
	var to_cam: Vector3 = (cam.global_position - lb.global_position)
	to_cam.y = 0.0
	print("BIDI %s text_direction=%d basis_x=%s basis_z=%s dot_face_to_cam=%.3f" % [
		tag, lb.text_direction, str(b.x.snapped(Vector3(0.01, 0.01, 0.01))), str(b.z.snapped(Vector3(0.01, 0.01, 0.01))),
		fwd_label.normalized().dot(to_cam.normalized())])
	print("BIDI %s text_codes=%s" % [tag, str(String(lb.text).unicode_at(0))])

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ms = m.mission
	var ret := Vector3(0.0, 0.0, 3.0)
	for d in m.doors:
		if String(d.get("kind", "")) == "phone" and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade("phone", ret)
	for i: int in 24: await process_frame
	var kp: Dictionary = ms.keepers["phone"]
	var lb: Label3D = kp["bubble"]
	var cam: Camera3D = m.player.cam
	# A: as the player finds it, set by the walk-up while arriving.
	_report("A_arrival", lb, cam)
	await _shot("/tmp/bidi_a.png")
	# B: the same keeper says the same line again, rebuilt in place.
	kp["armed"] = false
	ms._at_shop()
	_report("B_rebuilt", lb, cam)
	await _shot("/tmp/bidi_b.png")
	# C: the player steps to the side and the line is rebuilt again.
	m.player.teleport(m.player.global_position + Vector3(0.7, 0.0, 0.0))
	for i: int in 4: await process_frame
	ms._at_shop()
	_report("C_moved", lb, cam)
	await _shot("/tmp/bidi_c.png")
	print("BIDI frames written")
	quit(0)
