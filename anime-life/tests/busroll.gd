extends SceneTree
# A bump that is not symmetric under the wheels: the cushion at x 40, z -60 has pads at u 1.15..2.75 either side, so
# a bus driven 0.9 m off the bump centre puts one wheel line on a pad and the other in the gap. That is where the body
# should roll. Also captures a short run of frames around the bump for a clip.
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
	cam.global_position = Vector3(48.0, 3.2, -52.0)
	cam.look_at(Vector3(40.0, 1.1, -60.0), Vector3.UP)
	peak_i = await _scan()
	print("BR peak frame ", peak_i)
	await _clip()
	quit()
func _place() -> void:
	b.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(39.1, 0.0, -52.0))
	b.speed = 6.0
	b.lean = 0.0; b.lean_v = 0.0; b.pitch = 0.0; b.pitch_v = 0.0
func _scan() -> int:
	_place()
	var best := 0.0
	var bi := 0
	for i in 200:
		b.global_transform.origin.z -= 6.0 / 60.0
		b._body_lean(1.0 / 60.0)
		await physics_frame
		if absf(b.lean) > best:
			best = absf(b.lean); bi = i
	print("BR max roll %.4f (%.1f deg) pitch %.4f" % [best, rad_to_deg(best), b.pitch])
	return bi
func _clip() -> void:
	_place()
	var from_i: int = maxi(peak_i - 30, 0)
	for i in peak_i + 34:
		b.global_transform.origin.z -= 6.0 / 60.0
		b._body_lean(1.0 / 60.0)
		await physics_frame
		if i >= from_i and i % 2 == 0:
			cam.current = true
			for q in 3: await process_frame
			cam.current = true
			root.get_viewport().get_texture().get_image().save_png("/downloads/roll_%03d.png" % (i - from_i))
	print("BR clip frames done, roll now %.4f" % b.lean)
