extends SceneTree
# character close-up at the current tier: env OUT -> OUT.png. Used for the character rim before/after.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	m.get_node("Player").teleport(Vector3(3, 0.2, 30))
	var Q = root.get_node("Quality"); Q.manual = true; Q.set_tier(int(OS.get_environment("T")))
	var F = load("res://actors/character_fumi.gd")
	var last: Node3D = null
	for spec in [[Vector3(3.0, 0.2, 27.2), 0.0], [Vector3(4.3, 0.2, 26.4), 0.5]]:
		var n := Node3D.new(); n.set_script(F)
		m.add_child(n)
		n.global_position = spec[0]
		n.rotation.y = spec[1]
		n.setup(1.12)
		last = n
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + ".png")
	# a tier change back must put the character's own materials back
	var ch = last
	var ovr_high = ch.find_children("*", "MeshInstance3D", true, false)[0].get_surface_override_material(0)
	Q.set_tier(0)
	for i in 6: await process_frame
	var ovr_low = ch.find_children("*", "MeshInstance3D", true, false)[0].get_surface_override_material(0)
	print("RIM shot done high=", ovr_high.get_class() if ovr_high else "null", " low=", ovr_low.get_class() if ovr_low else "null")
	quit()
