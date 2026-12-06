extends SceneTree
# Why does the knock not fire in the real walk loop? Prints, each frame: the player's _h, its velocity, the distance to
# the resident, whether the camera cull considers the resident near, and what _knock_tick returns when called by hand.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/knockdiag.gd
var m
var peds_node
var ch
var p

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	for i in 40: await physics_frame
	peds_node = m.get_node_or_null("Pedestrians")
	if peds_node == null or peds_node.peds.is_empty():
		print("NO PEDS"); quit(); return
	p = peds_node.peds[0]
	ch = p.node
	var pl = m.player
	print("player class=", pl.get_class(), " has _h=", pl.get("_h") != null, " has velocity=", pl.get("velocity") != null)
	for i in 6:
		pl.global_position = ch.global_position + Vector3(0.45, 0.0, 0.45)
		pl.set("_h", Vector2(8.0, 8.0))
		await physics_frame
		var d: float = ch.global_position.distance_to(pl.global_position)
		var hv = pl.get("_h")
		var vv = pl.get("velocity")
		print("f", i, " _h=", hv, " vel=", vv, " dist=", "%.2f" % d, " down=", p.rd.is_down(),
			" tick=", peds_node._knock_tick(p, ch, 0.016))
	quit()
