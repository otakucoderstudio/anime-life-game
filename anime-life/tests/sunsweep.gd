extends SceneTree
var m
var cam
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 14: await process_frame
	m.get_node("DayNight").set_process(false)
	for ch in m.get_children():
		if ch is CanvasLayer: ch.visible = false
	for ci in m.find_children("*", "CanvasItem", true, false): ci.visible = false
	m.player.set_third_person(true); m.player.set_physics_process(false); m.player.set_process(false)
	m.player.teleport(Vector3(0, 0.0, -70)); m.player.yaw = 0.0; m.player.body.rotation.y = 0.0
	for i in 8: await process_frame
	cam = Camera3D.new(); root.add_child(cam); cam.current = true
	var pivot: Vector3 = m.player.global_position + Vector3(0, m.player.TP_HEAD, 0)
	cam.global_position = pivot + Vector3(m.player.TP_SHOULDER, 0.0, 3.0)
	cam.global_rotation = Vector3(0, 0, 0)
	for elev in [55.0, 32.0, 8.0]:
		m.sun.rotation_degrees = Vector3(-elev, 45.0, 0)
		m.sun_shadow_bias(elev)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/sw_%d.png" % int(elev))
		print("SW elev=%d bias=%.3f nbias=%.2f" % [int(elev), m.sun.shadow_bias, m.sun.shadow_normal_bias])
	quit()
