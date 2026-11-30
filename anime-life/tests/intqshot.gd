extends SceneTree
# Interior at the three Quality tiers: /downloads/al_intq_<kind>_t<tier>.png (desktop software render)
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 5: await process_frame
	m.enter("cafe", Vector3(0, 0.1, 0))
	for i in 20: await physics_frame
	m.player.pitch = 0.15
	for t in 3:
		root.get_node("Quality").set_tier(t)
		for i in 8: await physics_frame
		for i in 6: await process_frame
		print("INTQ tier ", t, " ambient ", m.env.ambient_light_energy)
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_intq_cafe_t%d.png" % t)
	quit()
