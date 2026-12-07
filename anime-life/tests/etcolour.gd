extends SceneTree
# IS OUR PREVIEW HONEST. Seven known flat swatches, rendered through the game's own environment and the room's own light,
# sampled at their centres in the output PNG and printed against the source. Pass 1 is unshaded, so it measures the
# pipeline (colour space, tonemap, glow, adjustments) and not the lighting. Pass 2 is the same swatches shaded by the room.
const OUT := "/tmp/al/scratch_png/"
const SRC := [
	["white", Color(1.0, 1.0, 1.0)],
	["grey", Color(0.5, 0.5, 0.5)],
	["sofa", Color(0.4196, 0.5098, 0.5255)],
	["red", Color(0.8, 0.12, 0.12)],
	["green", Color(0.15, 0.6, 0.2)],
	["blue", Color(0.12, 0.25, 0.75)],
	["black", Color(0.02, 0.02, 0.02)],
]
var m: Node

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m._fading = true
	for c in m.get_children():
		if c is CanvasLayer: c.visible = false
	m.enter("et_house_1_int", Vector3(0, 0.1, -20))
	for i in 20: await physics_frame
	var org: Vector3 = m.interior.global_position
	var e: Environment = m.env
	print("ENV tonemap=%d exposure=%.3f white=%.3f glow=%s adjust_on=%s b=%.2f c=%.2f s=%.2f" % [e.tonemap_mode, e.tonemap_exposure, e.tonemap_white, str(e.glow_enabled), str(e.adjustment_enabled), e.adjustment_brightness, e.adjustment_contrast, e.adjustment_saturation])
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 62.0
	var quads: Array = []
	var xs := []
	for i in SRC.size(): xs.append(-0.78 + float(i) * 0.26)
	for i in SRC.size():
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new(); qm.size = Vector2(0.20, 0.20); q.mesh = qm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = SRC[i][1]
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		q.material_override = mat
		q.position = Vector3(xs[i], 1.55, 0.30)
		q.rotation = Vector3(0, PI, 0)
		m.interior.add_child(q)
		quads.append(q)
	await process_frame
	cam.look_at_from_position(org + Vector3(0, 1.55, -1.60), org + Vector3(0, 1.55, 0.30), Vector3.UP)
	cam.current = true
	for i in 10: await process_frame
	await _shoot(cam, org, xs, "colour_unshaded", "unshaded")
	for q in quads:
		var mat2: StandardMaterial3D = (q as MeshInstance3D).material_override
		mat2.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	for i in 10: await process_frame
	await _shoot(cam, org, xs, "colour_lit", "lit")
	quit()

func _shoot(cam: Camera3D, org: Vector3, xs: Array, nm: String, tag: String):
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(OUT + nm + ".png")
	for i in xs.size():
		var wp: Vector3 = org + Vector3(xs[i], 1.55, 0.30)
		var sp: Vector2 = cam.unproject_position(wp)
		var px: Color = img.get_pixel(clampi(int(sp.x), 0, img.get_width() - 1), clampi(int(sp.y), 0, img.get_height() - 1))
		var s: Color = SRC[i][1]
		print("SWATCH %-6s %-8s src %3d,%3d,%3d  measured %3d,%3d,%3d  delta %+d,%+d,%+d" % [tag, SRC[i][0],
			int(round(s.r * 255.0)), int(round(s.g * 255.0)), int(round(s.b * 255.0)),
			int(round(px.r * 255.0)), int(round(px.g * 255.0)), int(round(px.b * 255.0)),
			int(round(px.r * 255.0)) - int(round(s.r * 255.0)), int(round(px.g * 255.0)) - int(round(s.g * 255.0)), int(round(px.b * 255.0)) - int(round(s.b * 255.0))])
