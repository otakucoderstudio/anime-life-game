extends SceneTree
# Drive the bus over a cushion bump and look at the body from one fixed camera, so the frames compare: with the
# suspension lean and with the body held level (what it looked like before).
var m
var b
var cam: Camera3D
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(40)
	b = m.bus
	b.set_process(false); b.set_physics_process(false)
	for c in m.get_children():
		if c is CanvasLayer: c.visible = false
	cam = Camera3D.new(); m.add_child(cam)
	cam.global_position = Vector3(-63.5, 3.4, -13.0)
	cam.look_at(Vector3(-70.0, 1.2, -20.0), Vector3.UP); cam.current = true
	await _run("lean", true)
	await _run("level", false)
	quit()
func _run(tag: String, lean: bool) -> void:
	# hump at x -70, z -20, travel axis z: approach from the north
	b.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-70.0, 0.0, -13.0))
	b.speed = 6.0
	var best := 0.0
	var shot := false
	for i in 260:
		b.global_transform.origin.z -= 6.0 / 60.0
		b._body_lean(1.0 / 60.0)
		if not lean: b.body.rotation = Vector3.ZERO
		await physics_frame
		best = maxf(best, absf(b.lean))
		if not shot and b.global_position.z <= -18.2:
			shot = true
			print("BR %s at z %.2f roll %.4f pitch %.4f" % [tag, b.global_position.z, b.lean, b.pitch])
			for q in 6: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/downloads/busrock_%s.png" % tag)
	print("BR %s max roll %.4f" % [tag, best])
