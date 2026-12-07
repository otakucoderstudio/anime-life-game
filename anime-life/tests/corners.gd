extends SceneTree
# WHAT STANDS AT EACH JUNCTION NOW, before the corner rule touches anything: every pole within 15 m of a junction centre,
# with its distance and which side of which road it sits on. Also two frames of the main crossing at 13:00.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 30: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	# every lamp instance in the scene, from both placement files
	var poles: Array = []
	for ch in m.find_children("Lights_*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (ch as MultiMeshInstance3D).multimesh
		if not String(ch.name).ends_with("_off") and not String(ch.name).contains("_off_"): continue
		for i in mm.instance_count:
			poles.append((ch as MultiMeshInstance3D).global_transform * mm.get_instance_transform(i).origin)
	print("CORNERS poles_total=%d nodes=%d" % [poles.size(), m.find_children("Lights_*", "MultiMeshInstance3D", true, false).size()])
	var js := [["Main x Avenue 1", Vector2(0.0, -38.75)], ["Main x Avenue 2", Vector2(0.0, -100.0)],
		["Side W x Avenue 1", Vector2(-70.0, -38.75)], ["Side E x Avenue 1", Vector2(70.0, -38.75)],
		["West Lane x Avenue 1", Vector2(-40.0, -38.75)], ["Sakura x Avenue 1", Vector2(40.0, -38.75)],
		["Main x North Connector", Vector2(0.0, -2.0)]]
	for j in js:
		var c: Vector2 = j[1]
		var near := []
		for p in poles:
			var d := Vector2(p.x, p.z).distance_to(c)
			near.append([d, p])
		near.sort_custom(func(a, b): return a[0] < b[0])
		var s := ""
		for e in near.slice(0, 3):
			s += " %.1f(%.0f,%.0f)" % [e[0], e[1].x, e[1].z]
		print("CORNERS %s within15=%d nearest=%s" % [j[0], near.filter(func(e): return e[0] <= 15.0).size(), s])
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 70.0
	cam.global_position = Vector3(9.0, 1.65, -26.0); cam.look_at(Vector3(0.0, 1.65, -38.75), Vector3.UP); cam.current = true
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/scratch_png/junction_%s_main.png" % OS.get_environment("CTAG"))
	cam.global_position = Vector3(-70.0, 1.65, -26.0); cam.look_at(Vector3(-70.0, 1.65, -38.75), Vector3.UP)
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/scratch_png/junction_%s_sidew.png" % OS.get_environment("CTAG"))
	quit()
