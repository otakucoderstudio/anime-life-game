extends SceneTree
# The menu board from the game's own path: does her texture land on the measured rectangle, the right way up, and does it
# read as a chalkboard rather than as a dark panel?
# Run: xvfb-run -a -s "-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/boardshot.gd
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	var room = m.interior
	var org: Vector3 = room.global_position
	var bf = room.get_node_or_null("BoardFace")
	var mi: MeshInstance3D = bf.get_node_or_null("BoardFace") if bf != null else null
	print("board node=", bf != null, " mesh=", mi != null)
	if mi != null:
		var bb: AABB = mi.get_aabb()
		print("board aabb x ", "%.2f" % bb.position.x, "..", "%.2f" % bb.end.x,
			" y ", "%.2f" % bb.position.y, "..", "%.2f" % bb.end.y, " z ", "%.2f" % bb.position.z, "..", "%.2f" % bb.end.z)
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); cam.fov = 60.0; room.add_child(cam); cam.current = true
	cam.global_position = org + Vector3(1.05, 1.60, -0.4)
	cam.look_at(org + Vector3(1.05, 2.05, 3.0), Vector3.UP)
	for k in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("res://board_face.png")
	print("done")
	quit()
