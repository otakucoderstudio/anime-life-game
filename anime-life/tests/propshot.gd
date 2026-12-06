extends SceneTree
# One frame of the cafe looking at where the loose props stand, for the before/after in the PR.
# AL_PROPS=0 gives the same frame without them.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/propshot.gd
var m

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	root.get_node("Quality").perf_overlay = false
	root.get_node("Quality").set_tier(2)          # High: interior shadows on, so the props read as sitting on the floor
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 26: await process_frame
	var pn: Node = m.interior.get_node_or_null("Props")
	print("props=", (pn.props.size() if pn != null else 0))
	# the props are in ROOM space; the room is built far from the street, so add its origin
	var org: Vector3 = m.interior.global_position
	var at: Vector3 = org + Vector3(1.35, 0.0, -1.52)
	m.player.teleport(org + Vector3(0.0, 0.1, -2.2))
	var look: Vector3 = at - m.player.global_position
	m.player.yaw = atan2(-look.x, -look.z)
	m.player.pitch = -0.22
	for i in 6: await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	var nm := "props_off" if OS.get_environment("AL_PROPS") == "0" else "props_on"
	img.save_png("/tmp/al/anime-life/%s.png" % nm)
	print("shot ", nm, " size=", img.get_size())
	quit()
