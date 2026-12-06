extends SceneTree
var m
var mi
func _face(kind: String, back: float) -> void:
	var ch: Node3D = mi.keepers[kind].node
	m.player.teleport(Vector3(ch.global_position.x, 0.1, ch.global_position.z - back))
	var look: Vector3 = ch.global_position - m.player.global_position
	m.player.yaw = atan2(-look.x, -look.z)
func _shot(name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png("/tmp/al/anime-life/%s.png" % name)
	print("shot ", name)
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	mi = m.mission
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 40: await process_frame
	_face("cafe", 2.6)
	for i in 2: await process_frame
	m.player.pitch = 0.05
	mi.keepers["cafe"]["cd"] = 60.0
	mi.keepers["cafe"]["bubble"].visible = true
	for i in 3: await process_frame
	var lb: Label3D = mi.keepers["cafe"]["bubble"]
	print("ASK state=", mi.state, " bubble_vis=", lb.visible, " bubble_world=", lb.global_position, " player=", m.player.global_position, " pitch=", m.player.pitch, " cam=", m.player.cam.global_position)
	_shot("m_1_ask")
	m.exit_interior()
	for i in 8: await process_frame
	m.player.teleport(Vector3(0, 0.1, -12))
	for i in 4: await process_frame
	_shot("m_2_hud")
	m._enter_fade("konbini", Vector3(0, 0.1, 0))
	for i in 40: await process_frame
	_face("konbini", 2.6)
	for i in 2: await process_frame
	m.player.pitch = 0.05
	mi.keepers["konbini"]["cd"] = 60.0
	mi.keepers["konbini"]["bubble"].visible = true
	for i in 3: await process_frame
	var kb: Label3D = mi.keepers["konbini"]["bubble"]
	print("DELIVER state=", mi.state, " bubble_vis=", kb.visible, " bubble_world=", kb.global_position)
	_shot("m_3_deliver")
	m.exit_interior()
	for i in 8: await process_frame
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 40: await process_frame
	_face("cafe", 2.6)
	mi.state = "failed"
	mi._say("cafe", "\u062e\u0644\u0635 \u0627\u0644\u0648\u0642\u062a. \u0627\u0644\u0631\u0627\u062c\u0644 \u0642\u0641\u0644 \u062e\u0644\u0627\u0635\u060c \u0628\u0644\u0627\u0634 \u062a\u0631\u0648\u062d\u0644\u0647 \u062f\u0644\u0648\u0642\u062a\u064a")
	for i in 2: await process_frame
	m.player.pitch = 0.05
	mi.keepers["cafe"]["cd"] = 60.0
	for i in 3: await process_frame
	print("LATE state=", mi.state, " bubble_vis=", mi.keepers["cafe"]["bubble"].visible)
	_shot("m_4_late")
	quit()
