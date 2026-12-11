extends SceneTree
# phone shop with stands: view at a wall row (OUT), then the phone with Take it (OUT2). env OUT, OUT2
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await physics_frame
	m.enter("phone", Vector3(0, 0.1, 0))
	for i in 6: await physics_frame
	var pl = m.player
	var st = m.interior.stands[7]
	pl.teleport(st.p + Vector3(0.0, 0, -1.6) + Vector3(0, 0.1, 0))
	var dv: Vector3 = st.p + Vector3(0, 0.1, 0) - (pl.global_position + Vector3(0, pl.EYE, 0))
	pl.yaw = atan2(-dv.x, -dv.z); pl.pitch = atan2(dv.y, Vector2(dv.x, dv.z).length())
	for i in 10: await physics_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	pl.touch._open = true
	for i in 6: await physics_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT2"))
	quit()
