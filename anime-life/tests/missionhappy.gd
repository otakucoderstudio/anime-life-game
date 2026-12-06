extends SceneTree
# The happy path only: ask at the cafe, walk out, deliver at the konbini, then come back and see what the cafe owner says.
var m
var mi
func _face_keeper(kind: String) -> void:
	var ch: Node3D = mi.keepers[kind].node
	m.player.teleport(Vector3(ch.global_position.x, 0.1, ch.global_position.z - 2.0))
	var look: Vector3 = ch.global_position - m.player.global_position
	m.player.yaw = atan2(-look.x, -look.z)
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	mi = m.mission
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 40: await process_frame
	_face_keeper("cafe")
	for i in 5: await process_frame
	print("H asked state=", mi.state)
	m.exit_interior()
	for i in 8: await process_frame
	m._enter_fade("konbini", Vector3(0, 0.1, 0))
	for i in 40: await process_frame
	_face_keeper("konbini")
	for i in 5: await process_frame
	print("H delivered state=", mi.state, " line='", mi.keepers["konbini"]["bubble"].text, "'")
	m.exit_interior()
	for i in 8: await process_frame
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 40: await process_frame
	_face_keeper("cafe")
	for i in 5: await process_frame
	print("H cafe state=", mi.state, " line='", mi.keepers["cafe"]["bubble"].text, "'")
	print("H done")
	quit()
