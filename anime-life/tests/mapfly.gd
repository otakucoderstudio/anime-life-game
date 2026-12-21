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
	# the map opens INSIDE the phone's Map app, never as a full-screen overlay
	var ph = m.get_node("PhoneHost")
	mf._open_map()
	await process_frame; await process_frame; await process_frame
	print("MAPFLY phone_open=", ph.is_open(), " map_in_phone=", mf.mapc != null, " overlay=", mf.full)
	if tag != "": root.get_viewport().get_texture().get_image().save_png("/tmp/mf_%s_full.png" % tag)
	if not ph.is_open() or mf.mapc == null or mf.full: fails += 1
	ph.close(); await process_frame
	if not mf.thumb.visible: fails += 1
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
	mf._set_fly(true); await physics_frame; await physics_frame
	if not p.fly: fails += 1
	var start := Vector3(0, 40.0, 0); p.teleport(start); p.fly = true
	p.yaw = 0.0; p.pitch = 0.0
	t.move = Vector2(0, -1)   # forward (-Z)
	for i in 120: await physics_frame
	t.move = Vector2.ZERO
	var moved: float = Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length()
	# THE CLAMP IS THE INVARIANT, and this test was written before it existed: it used to require the body to SIT at y 40.0,
	# which the clamp makes impossible - a start at 40.0 is pulled down to fly_wall_top - 1.7 * K = 38.4821 on the first frame
	# and held there. The two checks now assert the clamp rather than the old ceiling, which is why this suite has been red.
	var cap_top: float = p.fly_wall_top - 1.7 * p.K
	print("MAPFLY fly moved=", moved, " y=", p.global_position.y, " clamp=", cap_top)
	if moved < 10.0 or p.global_position.y > cap_top + 0.001: fails += 1
	# up button
	mf.up_held = true; for i in 30: await physics_frame
	mf.up_held = false
	print("MAPFLY after up y=", p.global_position.y)
	# pushing up must NOT beat the clamp: 45.0 was the old expectation and is unreachable by construction
	if p.global_position.y > cap_top + 0.001: fails += 1
	if tag != "": await process_frame; root.get_viewport().get_texture().get_image().save_png("/tmp/mf_%s_fly.png" % tag)
	# land: fly off, ends on a surface within 80 m below, then walking still collides (gravity, on floor)
	mf._set_fly(false); for i in 60: await physics_frame
	print("MAPFLY landed y=", p.global_position.y, " fly=", p.fly, " on_floor=", p.is_on_floor())
	if p.fly or not p.is_on_floor() or p.global_position.y > 30.0 or p.global_position.y < -2.0: fails += 1
	var lp: Vector3 = p.global_position
	t.move = Vector2(0, -1); for i in 30: await physics_frame
	t.move = Vector2.ZERO
	print("MAPFLY walk moved=", Vector2(p.global_position.x - lp.x, p.global_position.z - lp.z).length())
	print("MAPFLY DONE fails=", fails)
	quit()
