extends SceneTree
# Map + free fly: the map image paints, the minimap follows the player, the full map opens, Fly passes through a wall and lands on the ground, normal walking is back after.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await physics_frame
	var p = m.player; var mf = m.mapfly; var fails := 0
	var tag := OS.get_environment("SHOT")
	for i in 30: await physics_frame
	var ok_tex: bool = mf.tex != null and mf.tex.get_width() > 400
	print("MAPFLY tex=", mf.tex.get_width(), "x", mf.tex.get_height())
	if not ok_tex: fails += 1
	p.teleport(Vector3(0, 0.1, 0)); for i in 20: await physics_frame
	await process_frame; await process_frame
	if tag != "": root.get_viewport().get_texture().get_image().save_png("/tmp/mf_%s_mini.png" % tag)
	# full map
	var ev := InputEventScreenTouch.new(); ev.pressed = true; mf._open_map()
	await process_frame; await process_frame; await process_frame
	print("MAPFLY full=", mf.full, " size=", mf.mini.size)
	if tag != "": root.get_viewport().get_texture().get_image().save_png("/tmp/mf_%s_full.png" % tag)
	if not mf.full: fails += 1
	mf._mini_input(ev); await process_frame
	if mf.full or mf.mini.visible or mf.flybtn.visible or not mf.thumb.visible: fails += 1
	mf._open_map()   # open the map to reach the Fly button, as a player would
	await process_frame
	# overlap of the new controls with the touch layout
	var t = p.touch
	var rs: Array = [mf.thumb.get_global_rect(), t.btn.get_global_rect(), t.qbtn.get_global_rect(), t.base.get_global_rect()]
	var ov := false
	for i in rs.size():
		for j in range(i + 1, rs.size()):
			if rs[i].intersects(rs[j]): ov = true
	print("MAPFLY overlap=", ov, " thumb=", rs[0])
	if ov: fails += 1
	# fly through a house wall: aim at a core building, fly forward from the street
	mf._toggle_fly(); await physics_frame; await physics_frame
	if not p.fly: fails += 1
	var start := Vector3(0, 40.0, 0); p.teleport(start); p.fly = true
	p.yaw = 0.0; p.pitch = 0.0
	t.move = Vector2(0, -1)   # forward (-Z)
	for i in 120: await physics_frame
	t.move = Vector2.ZERO
	var moved: float = Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length()
	print("MAPFLY fly moved=", moved, " y=", p.global_position.y)
	if moved < 10.0 or absf(p.global_position.y - 40.0) > 0.5: fails += 1
	# up button
	mf.up_held = true; for i in 30: await physics_frame
	mf.up_held = false
	print("MAPFLY after up y=", p.global_position.y)
	if p.global_position.y < 45.0: fails += 1
	if tag != "": await process_frame; root.get_viewport().get_texture().get_image().save_png("/tmp/mf_%s_fly.png" % tag)
	# land: fly off, ends on a surface within 80 m below, then walking still collides (gravity, on floor)
	mf._toggle_fly(); for i in 60: await physics_frame
	print("MAPFLY landed y=", p.global_position.y, " fly=", p.fly, " on_floor=", p.is_on_floor())
	if p.fly or not p.is_on_floor() or p.global_position.y > 30.0 or p.global_position.y < -2.0: fails += 1
	var lp: Vector3 = p.global_position
	t.move = Vector2(0, -1); for i in 30: await physics_frame
	t.move = Vector2.ZERO
	print("MAPFLY walk moved=", Vector2(p.global_position.x - lp.x, p.global_position.z - lp.z).length())
	print("MAPFLY DONE fails=", fails)
	quit()
