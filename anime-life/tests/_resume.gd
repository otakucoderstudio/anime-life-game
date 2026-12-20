# WHAT A SECOND LAUNCH SEES. Starts the game with whatever save is on disk and prints the restored state, then saves again
# from a different place so a third launch would show the change.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p: Vector3 = m.player.global_position
	print("RESUME balance=%d owned=%s mission=%s hour=%.2f pos=(%.2f, %.2f, %.2f) room='%s'" % [m.mission.balance, str(m.mission.owned), String(m.mission.state), m.daynight.hour, p.x, p.y, p.z, m.inside_kind])
	# move somewhere recognisable and save the way the game would
	m.player.global_position = Vector3(-12.0, 0.1, 8.0)
	m.player.yaw = 0.75
	m.daynight.hour = 21.5
	m.mission.balance = 1200
	m.save_now("resume test")
	quit(0)
