# A DOOR IS WALKED THROUGH AT AN ANGLE, NOT ALONG ITS NORMAL. Same approach as _apronwalk.gd but aimed 30 deg off
# the door axis, and every frame's horizontal progress is recorded so a stop or a hesitation shows as a number
# instead of as "it looked fine". Rays and traces are printed; nothing here is inferred from a picture.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	var door := Vector3(269.96, 0.0, -99.09)
	var start := Vector3(268.20, 0.1, -94.60)     # 1.76 m to the side: the path meets the doorway at ~30 deg
	p.teleport(start)
	var to: Vector3 = door - start
	p.yaw = atan2(-to.x, -to.z)
	for i: int in 8: await process_frame
	print("APRONANGLE start (%.4f, %.4f) y %.4f yaw %.4f" % [p.global_position.x, p.global_position.z, p.global_position.y, p.yaw])
	var prev: Vector3 = p.global_position
	var worst := 1e9; var worst_at := 0
	Input.action_press("ui_up")
	var marks := []
	for f in 240:
		await physics_frame
		var step: float = Vector2(p.global_position.x - prev.x, p.global_position.z - prev.z).length()
		if f > 6 and f < 200 and step < worst: worst = step; worst_at = f
		prev = p.global_position
		if f % 20 == 0: marks.append("%d:(x %.3f z %.3f y %.3f)" % [f, p.global_position.x, p.global_position.z, p.global_position.y])
	Input.action_release("ui_up")
	print("APRONANGLE " + "  ".join(marks))
	print("APRONANGLE end (%.4f, %.4f) y %.4f  inside '%s'  smallest frame step %.5f m at frame %d" % [p.global_position.x, p.global_position.z, p.global_position.y, String(m.inside_kind), worst, worst_at])
	print("APRONANGLE reached the door (z <= -99.09): %s" % str(p.global_position.z <= -99.09))
	quit(0)
