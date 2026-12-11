extends SceneTree
# Bench at each bus stop; walk up, Sit shows, tap sits. env OUT = screenshot of the bench at the first stop
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await physics_frame
	print("OUTSIT seats ", m.outdoor_seats.size())
	var ok: bool = m.outdoor_seats.size() == 6
	var pl = m.player
	var sp: Vector3 = m.outdoor_seats[0]
	pl.teleport(sp + Vector3(0, 0.6, 1.0)); for i in 8: await physics_frame
	print("OUTSIT prompt=", pl.touch.obtn.text, " vis=", pl.touch.obtn.visible)
	if pl.touch.obtn.text != "Sit": ok = false
	pl.touch._open = true; for i in 4: await physics_frame
	print("OUTSIT sitting=", pl.sitting)
	if not pl.sitting: ok = false
	for i in 3: await physics_frame
	pl.touch._open = true; for i in 4: await physics_frame
	print("OUTSIT after stand sitting=", pl.sitting)
	if pl.sitting: ok = false
	print("OUTSIT ", "PASS" if ok else "FAIL")
	if OS.get_environment("OUT") != "":
		var cam: Camera3D = pl.cam
		cam.top_level = true; cam.fov = 60
		cam.global_position = sp + Vector3(2.5, 1.6, 3.0); cam.look_at(sp + Vector3(0, 0.5, 0), Vector3.UP)
		pl.set_physics_process(false)
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
