# IS THE INTERIOR LIT BY THE SUN OR BY ITS OWN LAMPS? Same camera inside the kit-0 room, two renders: one with the
# directional light at its normal energy, one with it at zero. If the room does not change, the sun is not lighting
# it and every window and door in the game is independent of daylight.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var sun: DirectionalLight3D = null
	for n in m.find_children("*", "DirectionalLight3D", true, false):
		sun = n; break
	if sun == null: print("SUNLIGHT no directional light in the tree"); quit(); return
	print("SUNLIGHT sun %s energy %.3f rotation %s" % [String(sun.name), sun.light_energy, str(sun.global_rotation)])
	var doors: Array = m.get("doors")
	var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr)
	m.call("_enter_seamless", dr)
	for i: int in 5: await process_frame
	var p = m.player
	p.teleport(Vector3(269.96, 0.55, -100.60)); p.yaw = PI
	for i: int in 5: await process_frame
	await _shot("/downloads/sun_on.png")
	var e := sun.light_energy
	sun.light_energy = 0.0
	for i: int in 4: await process_frame
	await _shot("/downloads/sun_off.png")
	sun.light_energy = e
	print("SUNLIGHT shot with the sun at %.3f and at 0.000, room at org (271.5, 0, -101.5) yaw PI, camera (269.96, 0.55, -100.60) yaw PI" % e)
	quit(0)
