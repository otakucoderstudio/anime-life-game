extends SceneTree
# One locked camera, the bus driven past it at the same speed twice: once with the body lean, once with the body held
# level (what it looked like before). Captured at the frame of peak lean, so the two frames are the same instant.
var m
var b
var cam: Camera3D
var peak_i := 0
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
	cam.global_position = Vector3(-61.5, 2.9, -11.5)
	cam.look_at(Vector3(-70.0, 1.1, -20.0), Vector3.UP)
	peak_i = await _scan()
	print("BR peak frame ", peak_i)
	await _run("lean", true)
	await _run("level", false)
	quit()
func _scan() -> int:
	b.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-70.0, 0.0, -13.0))
	b.speed = 6.0
	var best := 0.0
	var bi := 0
	for i in 260:
		b.global_transform.origin.z -= 6.0 / 60.0
		b._body_lean(1.0 / 60.0)
		await physics_frame
		if absf(b.pitch) > best:
			best = absf(b.pitch); bi = i
	return bi
func _run(tag: String, lean: bool) -> void:
	b.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-70.0, 0.0, -13.0))
	b.speed = 6.0
	b.lean = 0.0; b.lean_v = 0.0; b.pitch = 0.0; b.pitch_v = 0.0
	for i in peak_i + 1:
		b.global_transform.origin.z -= 6.0 / 60.0
		b._body_lean(1.0 / 60.0)
		if not lean: b.body.rotation = Vector3.ZERO
		await physics_frame
	cam.current = true
	for q in 6: await process_frame
	cam.current = true
	print("BR %s bus=%.2f roll %.4f pitch %.4f" % [tag, b.global_position.z, b.lean, b.pitch])
	root.get_viewport().get_texture().get_image().save_png("/downloads/busrock_%s.png" % tag)
