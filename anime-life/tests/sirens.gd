extends SceneTree
# Emergency traffic vehicles: lightbar flashes a/b only near the player, siren plays within range and stops far away. SHOT=1 saves a picture.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _chk(nm: String, ok: bool) -> int:
	print("SIREN ", nm, " ", "PASS" if ok else "FAIL"); return 0 if ok else 1
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(8)
	p = m.player; var tr = m.traffic; var fails := 0
	var em: Array = []
	for c in tr.cars: if c.has("bar"): em.append(c)
	if em.is_empty() and int(root.get_node("Quality").tier) < 2:
		print("SIREN skipped: no emergency cars in traffic at this tier (only High has 10 cars)"); print("SIREN DONE fails=0"); quit(0); return
	fails += _chk("emergency cars in traffic (%d)" % em.size(), em.size() >= 1)
	if em.is_empty(): print("SIREN DONE fails=", fails + 1); quit(1); return
	var c: Dictionary = em[0]
	var n: Node3D = c.n
	await _w(5)
	# stand 14 m from it, on the road, looking at it
	var pos: Vector3 = n.global_position
	p.teleport(pos + Vector3(14.0, 0.1, 0.0)); p.yaw = PI / 2.0; await _w(10)
	var a_seen := false; var b_seen := false
	for i in 60:
		await _w(1)
		if i == 20 and OS.get_environment("SHOT") != "":
			var d: Vector3 = n.global_position - p.global_position
			p.yaw = atan2(-d.x, -d.z)
			await process_frame; await process_frame
			root.get_viewport().get_texture().get_image().save_png("/downloads/al_siren.png")
		if c.bar.get_node("a").visible and c.bar.visible: a_seen = true
		if c.bar.get_node("b").visible and c.bar.visible: b_seen = true
	fails += _chk("bar visible near, both a and b seen", c.bar.visible and a_seen and b_seen)
	fails += _chk("siren playing near", c.siren.playing)
	p.teleport(Vector3(-300.0, 0.1, 200.0)); await _w(30)
	fails += _chk("bar hidden and siren stopped far away", not c.bar.visible and not c.siren.playing)
	print("SIREN DONE fails=", fails)
	quit(fails)
