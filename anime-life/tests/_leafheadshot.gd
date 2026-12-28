# THE PICTURE THAT EXPOSED THE BUG, TAKEN AGAIN AFTER THE FIX. Same camera as the black-triangle test and as
# _roomseamshot shot 3: org (269.96, 0.6, -100.6), yaw 0, looking at the east door from inside the kit-0 room.
# The leaf must be SHUT, so the player stands 3.5 m back (inside the room, past the 2.0909 m trigger) and a free
# camera holds the recorded view. The leaf's own base y is printed on the same line as the frame it was taken in.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var p = m.player
	# walk in so the room exists, the same way the seam shot did
	p.teleport(Vector3(269.96, 0.1, -94.6))
	var door := Vector3(269.96, 0.0, -99.09)
	var to: Vector3 = door - p.global_position
	p.yaw = atan2(-to.x, -to.z)
	for i: int in 10: await process_frame
	Input.action_press("ui_up")
	var f := 0
	while f < 400 and m.interior == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 8: await process_frame
	print("LEAFHEAD walked in %d frames  interior=%s" % [f, str(m.interior != null)])
	# stand back inside the room, past the trigger, so the leaf is shut
	p.teleport(Vector3(269.96, 0.6, -102.6))
	for i: int in 40: await process_frame
	# the recorded camera, held independently of the player
	var cam := Camera3D.new()
	cam.fov = 70.0
	root.add_child(cam)
	cam.global_position = Vector3(269.96, 0.6, -100.6)
	cam.rotation = Vector3(0.0, 0.0, 0.0)
	cam.current = true
	for i: int in 10: await process_frame
	var ff = m.get("far_field")
	var rec: Array = []
	for r in ff.get("et_leaf"):
		if (r[1] as Array).size() > 0: rec = r; break
	var b0: Transform3D = (rec[1] as Array)[0]
	var ops: Array = rec[2]
	print("LEAFHEAD cam (%.2f, %.2f, %.2f) yaw %.2f  player (%.2f, %.2f)  leaf org y %.4f  ops[0] %.4f  interior=%s" % [
		cam.global_position.x, cam.global_position.y, cam.global_position.z, cam.rotation.y,
		p.global_position.x, p.global_position.z, b0.origin.y, float(ops[0]), str(m.interior != null)])
	await _shot("/downloads/leaf_head_fixed.png")
	print("LEAFHEAD shot 1 saved /downloads/leaf_head_fixed.png  (the recorded camera, 1.51 m from the leaf)")
	# THE RECORDED CAMERA CANNOT SEE THE HEAD. At 1.51 m with a 70 deg vertical FOV the visible band is
	# 0.6 +- 1.06 m, so a 2.1999 head is 0.54 m above the top of the frame and the picture cannot show the
	# band at all. Same axis, same yaw, far enough back for both the leaf's top edge and the head to be in frame.
	# YAW 0 AT THAT SPOT FACES THE BACK WALL, NOT THE DOOR. The room's back wall is at z -102.994 and the east
	# door leaf is at z -99.086, behind a camera looking down -z. The door is seen from inside with yaw PI.
	cam.global_position = Vector3(269.96, 0.6, -102.6)
	cam.rotation = Vector3(0.0, PI, 0.0)
	for i: int in 6: await process_frame
	print("LEAFHEAD cam2 (%.2f, %.2f, %.2f) yaw %.2f  distance to leaf %.4f m  visible band y %.4f..%.4f" % [
		cam.global_position.x, cam.global_position.y, cam.global_position.z, cam.rotation.y,
		abs(cam.global_position.z - (-99.086)),
			cam.global_position.y - abs(cam.global_position.z - (-99.086)) * tan(deg_to_rad(35.0)),
		cam.global_position.y + abs(cam.global_position.z - (-99.086)) * tan(deg_to_rad(35.0))])
	await _shot("/downloads/leaf_head_gap.png")
	print("LEAFHEAD shot 2 saved /downloads/leaf_head_gap.png")
	quit(0)
