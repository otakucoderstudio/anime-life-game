extends SceneTree
# The doorway picture on its own: every other mesh in the room hidden, so the quad's position, size and texture are plain.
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
		var dv: MeshInstance3D = null
		for n in ins.find_children("DoorView", "MeshInstance3D", true, false): dv = n
		if dv == null:
			print("NO DOORVIEW in %s" % kind); m.exit_interior(); continue
		var p: Vector3 = dv.global_position - ip
		for n in ins.find_children("*", "MeshInstance3D", true, false):
			if n != dv: n.visible = false
		var mat: StandardMaterial3D = dv.material_override
		var tex: Texture2D = mat.albedo_texture
		print("=== %s pos=%s size=%s tex=%s texsize=%s" % [kind, str(p), str((dv.mesh as PlaneMesh).size), str(tex), str(tex.get_size() if tex != null else Vector2.ZERO)])
		cam.global_position = Vector3(ip.x + p.x, 1.25, ip.z + p.z + 1.8)
		cam.look_at(Vector3(ip.x + p.x, 1.0, ip.z + p.z), Vector3.UP)
		for i2 in 5: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/dvo_%s.png" % kind)
		# the texture on its own, straight to a png, so the picture itself can be looked at
		if tex != null:
			var img := tex.get_image()
			if img != null: img.save_png("/tmp/al/anime-life/dvtex_%s.png" % kind)
		print("SAVED dvo_%s" % kind)
		m.exit_interior()
		for i3 in 6: await process_frame
	quit()
