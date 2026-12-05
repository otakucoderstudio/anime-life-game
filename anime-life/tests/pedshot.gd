extends SceneTree
# Pedestrians on the Main Street pavement: a shot down the street, plus the frame cost with them and without.
var m
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(120)
	var ped = m.get_node_or_null("Pedestrians")
	print("PD peds=", ped.peds.size() if ped != null else -1)
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var p = m.player
	p.teleport(Vector3(9.6, 0.40, -8.0))
	await _w(10)
	cam = root.get_viewport().get_camera_3d()
	var t0 := Time.get_ticks_usec()
	for i in 90:
		cam.current = true
		await process_frame
	print("PD with peds: %.2f ms/frame" % ((Time.get_ticks_usec() - t0) / 90000.0))
	cam.current = true
	for q in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/downloads/ped_street.png")
	print("PD positions: ", str(ped.peds.map(func(x): return [x.node.global_position.snapped(Vector3(0.1,0.1,0.1)), x.node.current])))
	ped.visible = false
	await _w(4)
	var t1 := Time.get_ticks_usec()
	for i in 90:
		cam.current = true
		await process_frame
	print("PD without peds: %.2f ms/frame" % ((Time.get_ticks_usec() - t1) / 90000.0))
	quit()
