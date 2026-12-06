extends SceneTree
# One frame of the talk: the player stands in front of a resident and looks at them. AL_NOTALK=1 gives the before frame.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	m.get_node("DayNight").set_process(false)
	root.get_node("Quality").perf_overlay = false
	root.get_node("Quality").people_pick(2)
	for i in 8: await process_frame
	var peds = m.get_node("Pedestrians")
	print("T peds=", peds.peds.size())
	if peds.peds.is_empty(): print("T none"); quit(); return
	var p: Dictionary = peds.peds[0]
	var ch: Node3D = p.node
	# stand 2.2 m in front of them, on the same pavement line, looking at them
	var dir := Vector3(0, 0, 1) if ch.global_position.z > -30.0 else Vector3(0, 0, -1)
	var stand: Vector3 = ch.global_position + dir * 2.2
	m.player.teleport(Vector3(stand.x, 0.45, stand.z))
	var look: Vector3 = ch.global_position - m.player.global_position
	m.player.yaw = atan2(-look.x, -look.z)
	for i in 7: await process_frame
	if float(p.talk_t) <= 0.0 and OS.get_environment("AL_NOTALK") != "1": peds._say(p, peds._line(p))
	await process_frame
	print("T talking=", float(p.talk_t), " bubble=", (p.bubble != null and (p.bubble as Label3D).visible))
	for hc in m.get_children():
		if hc is CanvasLayer: hc.visible = false
	for rc in root.get_children():
		if rc is CanvasItem: rc.visible = false
	await process_frame
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("/tmp/al/anime-life/talk_shot.png")
	print("T shot")
	quit()
