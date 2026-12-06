extends SceneTree
# Fixed camera on the shop row, so a facade change can be compared frame for frame. AL_TAG prefix. AL_HOUR light hour.
var m
func _initialize():
	var tag: String = OS.get_environment("AL_TAG") if OS.get_environment("AL_TAG") != "" else "x"
	var hour: float = float(OS.get_environment("AL_HOUR")) if OS.get_environment("AL_HOUR") != "" else 15.0
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false)
	dn.hour = hour; dn.apply()
	for i in 6: await process_frame
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in m.find_children("*", "CanvasItem", true, false): ci.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 55.0
	cam.global_position = Vector3(-4.0, 1.7, -3.0)
	cam.look_at(Vector3(14.0, 6.0, -14.0), Vector3.UP)
	cam.current = true
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/gl_%s_a.png" % tag)
	cam.global_position = Vector3(0.0, 1.7, -30.0)
	cam.look_at(Vector3(0.0, 5.0, -100.0), Vector3.UP)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/gl_%s_b.png" % tag)
	print("GL %s hour=%.1f saved" % [tag, hour])
	quit()
