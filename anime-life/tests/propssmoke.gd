extends SceneTree
# Smoke: every room kind builds, and the loose props do not break the ones with odd furniture layouts.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/propssmoke.gd
var m

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 4: await process_frame
	root.get_node("Quality").perf_overlay = false
	for kind in ["cafe", "konbini", "supermarket", "pharmacy", "ramen", "bookstore", "home", "phone"]:
		m._enter_fade(kind, Vector3(0, 0.1, 0))
		for i in 8: await process_frame
		var pn: Node = m.interior.get_node_or_null("Props")
		var n := 0
		var low := 0.0
		if pn != null:
			n = pn.props.size()
			for pr in pn.props: low = minf(low if low != 0.0 else 99.0, pr.body.global_position.y - m.interior.global_position.y)
		print("ROOM ", kind, " props=", n, " lowest_y=", "%.3f" % low)
		m.exit_interior()
		for i in 5: await process_frame
	quit()
