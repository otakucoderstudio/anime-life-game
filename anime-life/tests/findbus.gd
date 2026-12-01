extends SceneTree
# The bus can be found: a label under the map thumbnail gives its distance and direction, and the open map marks it. SHOT=1 saves pictures.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _pf() -> void:
	for i in 3: await process_frame
func _chk(nm: String, ok: bool) -> int:
	print("FINDBUS ", nm, " ", "PASS" if ok else "FAIL"); return 0 if ok else 1
func _shot(tag: String) -> void:
	if OS.get_environment("SHOT") == "": return
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/al_findbus_%s.png" % tag)
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(8)
	p = m.player; var mf = m.mapfly; var b = m.bus; var fails := 0
	print("FINDBUS spawn at ", p.global_position, " bus at ", b.global_position)
	# 60 m west of the bus on the road, looking at it (east = +X)
	p.teleport(Vector3(b.global_position.x - 60.0, 0.1, b.global_position.z)); p.yaw = -PI / 2.0; await _w(10); await _pf()
	print("FINDBUS label: ", mf.finder.text)
	fails += _chk("label shows bus, distance, ahead", mf.finder.visible and mf.finder.text.begins_with("Bus  60") and mf.finder.text.ends_with("^"))
	await _shot("1_ahead")
	p.yaw = PI / 2.0; await _w(2); await _pf()
	fails += _chk("behind", mf.finder.text.ends_with("v"))
	p.yaw = 0.0; await _w(2); await _pf()
	fails += _chk("to the right when facing north (bus is east)", mf.finder.text.ends_with(">"))
	p.yaw = PI; await _w(2); await _pf()
	print("FINDBUS south label: ", mf.finder.text, " yaw ", p.yaw)
	fails += _chk("to the left when facing south", mf.finder.text.ends_with("<"))
	p.teleport(Vector3(b.global_position.x - 6.0, 0.1, b.global_position.z)); await _w(10); await _pf()
	fails += _chk("hidden when you are at the bus", not mf.finder.visible)
	p.teleport(Vector3(b.global_position.x - 60.0, 0.1, b.global_position.z)); p.yaw = -PI / 2.0; await _w(5)
	mf._open_map(); await _w(5)
	fails += _chk("map open: label hidden", not mf.finder.visible)
	await _shot("2_map")
	print("FINDBUS DONE fails=", fails)
	quit(fails)
