extends SceneTree
# The mission, end to end, with no walking: start it at the cafe, run the clock out, retry, deliver at the konbini.
var m
var mi

func _face_keeper(kind: String) -> void:
	var kp: Dictionary = mi.keepers[kind]
	var ch: Node3D = kp.node
	var stand: Vector3 = ch.global_position + Vector3(0.0, 0.0, -2.0)   # the keeper faces the door, so -Z is in front
	m.player.teleport(Vector3(stand.x, 0.1, stand.z))
	var look: Vector3 = ch.global_position - m.player.global_position
	m.player.yaw = atan2(-look.x, -look.z)

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 15: await process_frame
	mi = m.mission
	print("M start state=", mi.state, " hud=", mi.hud)
	# 1. the cafe
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 50: await process_frame
	print("M cafe keepers=", mi.keepers.keys())
	_face_keeper("cafe")
	for i in 6: await process_frame
	print("M after asking: state=", mi.state, " deadline=", snappedf(mi.deadline, 0.01), " hour=", snappedf(m.get_node("DayNight").hour, 0.01), " hud='", mi.hud.text if mi.hud != null else "", "' visible=", mi.hud.visible)
	# 2. the clock runs out
	m.get_node("DayNight").hour = mi.deadline + 1.0
	for i in 3: await process_frame
	print("M after the clock: state=", mi.state)
	# 3. retry: step away first, then come back
	m.player.teleport(m.player.global_position + Vector3(0, 0, 4.0))
	for i in 3: await process_frame
	_face_keeper("cafe")
	for i in 6: await process_frame
	print("M retry: state=", mi.state)
	# 4. deliver at the konbini
	m.exit_interior()
	for i in 10: await process_frame
	m._enter_fade("konbini", Vector3(0, 0.1, 0))
	for i in 50: await process_frame
	print("M konbini keepers=", mi.keepers.keys())
	m.player.teleport(m.player.global_position + Vector3(0, 0, 4.0))
	for i in 3: await process_frame
	_face_keeper("konbini")
	for i in 6: await process_frame
	print("M after delivery: state=", mi.state)
	# 5. the world notices: the cafe owner has something else to say
	m.exit_interior()
	for i in 10: await process_frame
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 50: await process_frame
	m.player.teleport(m.player.global_position + Vector3(0, 0, 4.0))
	for i in 3: await process_frame
	_face_keeper("cafe")
	for i in 6: await process_frame
	print("M cafe after: state=", mi.state, " line='", mi.keepers["cafe"]["bubble"].text, "'")
	print("M done")
	quit()
