# HOW MUCH LIGHT DOES A SHUT LEAF TAKE OUT OF THE ROOM? The leaf opens by itself at 2.0909 m, so from inside the room
# it is always open and the player can never see a shut one. This probe forces it shut: after the far field's own
# _process has moved it, the instance transform and the body are put back to the shut base every frame. Two renders
# from the same camera, same frame count, differing only in that.
extends SceneTree
var ff
var rec: Array = []
var shut_i := 0
var force := false   # held every frame up to the capture, or the far field re-opens the leaf mid-shot
func _force_shut() -> void:
	var lmm: MultiMesh = rec[0]
	var bases: Array = rec[1]
	var b: Transform3D = bases[shut_i]
	lmm.set_instance_transform(shut_i, b)
	var ent: Array = rec[3][shut_i]
	(ent[0] as Node3D).transform = Transform3D(b.basis, b * (ent[2] as Vector3))
func _shot(p: String) -> void:
	# THE FORCE HAS TO RUN DURING THE SHOT'S OWN FRAMES. Forcing the leaf shut in a loop before the capture, then
	# awaiting frames inside _shot, lets the far field's _process move it open again - the "shut" picture is an open
	# one. Whatever the picture shows has to be held every frame up to the capture.
	for i: int in 3:
		await process_frame
		if force: _force_shut()
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	ff = m.get("far_field")
	var doors: Array = m.get("doors")
	var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr)
	m.call("_enter_seamless", dr)
	for i: int in 5: await process_frame
	var p = m.player
	# LOOK AT THE DOORWAY, NOT AWAY FROM IT. The first version stood inside facing -z, so the door was behind the
	# camera and the two pictures could not have differed: 0.001 of 76.5 luminance and 37 pixels changed, which is
	# the leaf itself at the edge of frame. The question is what the doorway puts into the room, so it has to be in
	# the picture.
	p.teleport(Vector3(269.96, 0.55, -100.60))
	p.yaw = PI
	for i: int in 5: await process_frame
	# the leaf nearest this door
	var best := 1e9
	for r in ff.get("et_leaf"):
		var bs: Array = r[1]
		for i in bs.size():
			var d2: float = (bs[i] as Transform3D).origin.distance_to(Vector3(269.96, 0.0, -99.09))
			if d2 < best: best = d2; rec = r; shut_i = i
	print("LEAFLIGHT leaf at (%.3f, %.3f, %.3f), %.2f m from the door centre" % [(rec[1][shut_i] as Transform3D).origin.x, (rec[1][shut_i] as Transform3D).origin.y, (rec[1][shut_i] as Transform3D).origin.z, best])
	# WAIT FOR IT TO BE FULLY OPEN. The first run shot at lo 0.300, i.e. with the leaf still covering 70% of the
	# opening, so it compared mostly-shut against shut and could not have found a difference.
	var waited := 0
	while float((rec[2] as Array)[shut_i]) < 0.99 and waited < 180:
		await process_frame; waited += 1
	await _shot("/downloads/leaf_open.png")
	print("LEAFLIGHT open shot done after %d frames, lo = %.3f" % [waited, float((rec[2] as Array)[shut_i])])
	force = true
	for i: int in 4:
		await process_frame
		_force_shut()
	await _shot("/downloads/leaf_shut.png")
	print("LEAFLIGHT shut shot done, forced to the shut base every frame, lo now %.3f" % float((rec[2] as Array)[shut_i]))
	quit(0)
