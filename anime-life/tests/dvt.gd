extends SceneTree
# Straight at the doorway picture from 1.8 m, then again with the picture hidden: if the two frames are the same, the picture
# is not what the doorway is showing.
var KINDS := ["inf3_f_grey_unfinished"]
var m
func _initialize():
	var env := OS.get_environment("IF_KINDS")
	if env != "": KINDS = Array(env.split(","))
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 25: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false); dn.hour = 13.0; dn.apply()
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in m.find_children("*", "CanvasItem", true, false): ci.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 70.0; cam.current = true
	for kind in KINDS:
		await m._enter_fade(kind, Vector3(9.72, 0, -15.02))
		for i in 18: await process_frame
		var ins = m.interior
		var ip: Vector3 = ins.global_position
		var dv: Node3D = null
		for n in ins.find_children("DoorView", "MeshInstance3D", true, false): dv = n
		if dv == null:
			print("NO DOORVIEW in %s" % kind); m.exit_interior(); continue
		var p: Vector3 = dv.global_position - ip
		print("=== %s doorview local=%s size=%s" % [kind, str(p), str((dv.mesh as PlaneMesh).size)])
		cam.global_position = Vector3(ip.x + p.x, 1.25, ip.z + p.z + 1.8)
		cam.look_at(Vector3(ip.x + p.x, 1.0, ip.z + p.z), Vector3.UP)
		for i2 in 5: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/dvt_%s.png" % kind)
		dv.visible = false
		for i3 in 3: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/dvt_%s_noDV.png" % kind)
		print("SAVED dvt_%s" % kind)
		m.exit_interior()
		for i4 in 6: await process_frame
	quit()
