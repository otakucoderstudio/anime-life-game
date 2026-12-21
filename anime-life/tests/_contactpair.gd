# THE PAIR, ONE SESSION. The world is built twice in this process with AL_CONTACT off and then on, and the same two cameras
# are shot each time: the near view the earlier street frames used, and a distance a player actually stands at. Grey smudges
# at ten metres are the failure mode and they are invisible in a tight crop.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _views(m, tag: String) -> void:
	var p = m.player
	p.teleport(Vector3(240.0, 0.1, -96.0)); p.yaw = atan2(-1.0, 0.0)
	for i: int in 10: await process_frame
	await _shot("/tmp/contact_%s_near.png" % tag)
	p.teleport(Vector3(248.0, 0.1, -96.0)); p.yaw = atan2(-1.0, 0.0)
	for i: int in 10: await process_frame
	await _shot("/tmp/contact_%s_far.png" % tag)
func _initialize() -> void:
	OS.set_environment("AL_CONTACT", "0")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	await _views(m, "off")
	m.queue_free()
	for i: int in 20: await process_frame
	OS.set_environment("AL_CONTACT", "1")
	var m2 = load("res://world/main.tscn").instantiate(); root.add_child(m2)
	for i: int in 60: await process_frame
	await _views(m2, "on")
	var n := 0
	for gi in m2.find_children("*", "MultiMeshInstance3D", true, false):
		if String(gi.name).begins_with("Contact_"): n += 1
	print("CONTACT pairs shot; %d contact multimeshes in the on-build" % n)
	quit(0)
