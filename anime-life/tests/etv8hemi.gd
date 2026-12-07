extends SceneTree
var m: Node
var org: Vector3
var cam: Camera3D
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	org = m.interior.global_position
	for c in m.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var we := m.get_viewport().world_3d.environment
	print("HEMI env object %s | ambient_source %d colour %s energy %.2f" % [str(we), we.ambient_light_source if we != null else -1, str(we.ambient_light_color) if we != null else "none", we.ambient_light_energy if we != null else -1.0])
	var wenv := m.find_children("*", "WorldEnvironment", true, false)
	print("HEMI WorldEnvironment nodes in the scene: %d" % wenv.size())
	var mi: MeshInstance3D = m.interior.find_children("*et_house_1_int*", "MeshInstance3D", true, false)[0]
	var sh: Shader = load("res://tests/hemi.gdshader")
	var sm := ShaderMaterial.new(); sm.shader = sh
	mi.material_override = sm
	print("HEMI shader applied to %s" % str(mi.name))
	cam = Camera3D.new(); root.add_child(cam); cam.near = 0.05; cam.far = 200.0; cam.fov = 70.0
	cam.global_position = org + Vector3(1.85, 4.98, 2.20)
	cam.look_at(org + Vector3(1.85, 2.20, -0.60), Vector3.UP)
	cam.make_current()
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("/downloads/after-07-hemi.png")
	print("HEMI cap pixel at (300,500) is %s" % str(img.get_pixel(300, 500)))
	cam.global_position = org + Vector3(-1.90, 2.10, 0.90)
	cam.look_at(org + Vector3(1.40, 1.20, 0.90), Vector3.UP)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/after-05-hemi.png")
	print("HEMI done")
	quit()
