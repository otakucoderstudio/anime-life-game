extends SceneTree
# How much of the doorway picture the room lets through, as the picture is moved back into the room. The frame with the picture
# hidden is the reference: the visible area of the picture is the number of pixels that differ from it.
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
		var z0: float = p.z
		cam.global_position = Vector3(ip.x + p.x, 1.25, ip.z + z0 + 1.8)
		cam.look_at(Vector3(ip.x + p.x, 1.0, ip.z + z0), Vector3.UP)
		# reference: picture hidden
		dv.visible = false
		for i2 in 4: await process_frame
		await RenderingServer.frame_post_draw
		var ref: Image = root.get_viewport().get_texture().get_image()
		dv.visible = true
		for dz in [0.0, 0.05, 0.10, 0.15, 0.20, 0.30, 0.45]:
			dv.position.z = z0 + dz
			for i3 in 3: await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = root.get_viewport().get_texture().get_image()
			var n := 0; var x0 := 9999; var x1 := -1; var y0 := 9999; var y1 := -1
			for y in range(0, img.get_height(), 2):
				for x in range(0, img.get_width(), 2):
					var a := img.get_pixel(x, y); var b := ref.get_pixel(x, y)
					if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.02:
						n += 1
						x0 = mini(x0, x); x1 = maxi(x1, x); y0 = mini(y0, y); y1 = maxi(y1, y)
			print("%s dz=%.2f z=%.2f visible_px=%d bbox=(%d,%d)-(%d,%d)" % [kind, dz, z0 + dz, n, x0, y0, x1, y1])
			if dz == 0.20: img.save_png("/tmp/al/anime-life/dvz020_%s.png" % kind)
		m.exit_interior()
		for i4 in 6: await process_frame
	quit()
