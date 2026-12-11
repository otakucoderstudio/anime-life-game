extends SceneTree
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
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 40: await process_frame
	_face_keeper("cafe")
	for i in 2: await process_frame
	m.player.pitch = 0.34   # step back so the bubble is in frame
	mi.keepers["cafe"]["cd"] = 60.0
	for i in 2: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/mission_1_ask.png")
	print("S 1 state=", mi.state)
	m.exit_interior()
	for i in 8: await process_frame
	m.player.teleport(Vector3(0, 0.1, -12))
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/mission_2_hud.png")
	print("S 2 hud='", mi.hud.text, "'")
	m._enter_fade("konbini", Vector3(0, 0.1, 0))
	for i in 40: await process_frame
	_face_keeper("konbini")
	for i in 2: await process_frame
	m.player.pitch = 0.34
	mi.keepers["konbini"]["cd"] = 60.0
	for i in 2: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/mission_3_deliver.png")
	print("S 3 state=", mi.state)
	quit()
