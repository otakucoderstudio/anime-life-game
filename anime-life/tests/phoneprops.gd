extends SceneTree
# Why does a prop in the phone shop settle low? Prints the room's prop positions and every solid box that overlaps
# one of them, in room space.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/phoneprops.gd
var m

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 4: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 8: await process_frame
	m.exit_interior()
	for i in 5: await process_frame
	m._enter_fade("phone", Vector3(0, 0.1, 0))
	for i in 40: await process_frame
	var room: Node3D = m.interior
	if room == null:
		print("PHONE ROOM DID NOT BUILD"); quit(); return
	var org: Vector3 = room.global_position
	print("room org=", org, " hx=", room.hx, " hz=", room.hz, " solids=", room.solids.size())
	for i in 120: await physics_frame
	var pn: Node = room.get_node_or_null("Props")
	for pr in pn.props:
		var p: Vector3 = pr.body.global_position - org
		print("PROP ", pr.body.name, " room_pos=", p, " sleeping=", pr.body.sleeping, " y=", "%.3f" % p.y)
		for b in room.solids:
			var s: Vector3 = b.s
			var c: Vector3 = b.p
			var dx: float = absf(p.x - c.x) - s.x * 0.5
			var dz: float = absf(p.z - c.z) - s.z * 0.5
			var top: float = c.y + s.y * 0.5
			if dx < 0.0 and dz < 0.0:
				print("   overlaps solid at ", c, " size=", s, " top=", "%.3f" % top, " prop_bottom=", "%.3f" % (p.y - 0.17))
	quit()
