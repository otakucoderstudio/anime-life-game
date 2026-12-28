# THE REAL PLAYER AT THE KIT-0 APRON. Every earlier measurement of this used a bare CharacterBody3D with
# move_and_slide and no step-up at all - which measures Godot, not this game. The player carries the step-up code,
# so the only body that can answer "can he climb it" is the player.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	p.teleport(Vector3(269.96, 0.1, -94.60))
	var to := Vector3(269.96, 0.0, -99.09) - Vector3(269.96, 0.0, -94.60)
	p.yaw = atan2(-to.x, -to.z)
	for i: int in 8: await process_frame
	print("APRONWALK start (%.4f, %.4f) y %.4f  indoor %s  on_floor %s" % [p.global_position.x, p.global_position.z, p.global_position.y, str(p.indoor), str(p.is_on_floor())])
	Input.action_press("ui_up")
	var marks := []
	for f in 240:
		await physics_frame
		if f % 20 == 0:
			marks.append("%d:(z %.3f y %.3f)" % [f, p.global_position.z, p.global_position.y])
	Input.action_release("ui_up")
	print("APRONWALK " + "  ".join(marks))
	print("APRONWALK end z %.4f y %.4f  indoor %s  lifts %d  inside '%s'" % [p.global_position.z, p.global_position.y, str(p.indoor), int(p.get("_lifts")), String(m.inside_kind)])
	print("APRONWALK reached the door (z <= -99.09): %s" % str(p.global_position.z <= -99.09))
	quit(0)
