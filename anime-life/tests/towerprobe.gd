extends SceneTree
# WHAT A TOWER GLB IS, from the street. Puts the camera at eye height in front of one generated block and shoots its ground
# floor, which is the only way to answer "exterior only, or an enterable ground floor" without guessing from triangle counts.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 24: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v4.json"))
	var tg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/towers_g.json"))
	var l: Dictionary = {}
	for x in map.lots:
		if String(x.id) == "G1": l = x
	if l.is_empty(): print("TOWERPROBE no G1"); quit(); return
	# +Z face of the lot, a shopfront's distance out, at eye height
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 60.0
	var c := Vector3(float(l.cx), 1.7, float(l.z1) + 7.0)
	cam.global_position = c
	cam.look_at(Vector3(float(l.cx), 1.4, float(l.cz)), Vector3.UP)
	cam.current = true
	print("TOWERPROBE G1 asset=%s cam=(%.1f,%.1f,%.1f) lot z1=%.1f" % [tg["G1"].asset, c.x, c.y, c.z, float(l.z1)])
	# does anything in the district own a door trigger on this lot?
	var near := 0
	for dr in m.doors:
		if absf(float(dr.p[0]) - float(l.cx)) < 8.0 and absf(float(dr.p[2]) - float(l.cz)) < 8.0: near += 1
	print("TOWERPROBE door triggers within 8 m of G1: %d" % near)
	for i2 in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/tower_g1_front.png")
	print("TOWERPROBE frame written")
	quit()
