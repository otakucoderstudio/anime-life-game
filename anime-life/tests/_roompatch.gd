# WHAT DRAWS ONE PATCH OF THE FRAME. Average colour of a 40x40 box in the middle of the green mass, with one top-level node of
# the world hidden at a time; the node whose hiding changes that patch is the one drawing it.
extends SceneTree

func _patch() -> Color:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var acc := Color(0, 0, 0, 0)
	var n := 0
	for y in range(320, 400):
		for x in range(200, 480):
			var c := img.get_pixel(x, y)
			acc.r += c.r; acc.g += c.g; acc.b += c.b; n += 1
	return Color(acc.r / n, acc.g / n, acc.b / n)

func _initialize() -> void:
	var kind := OS.get_environment("AL_KIND")
	if kind == "": kind = "phone"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ret := Vector3(0.0, 0.0, 3.0)
	for d in m.doors:
		if String(d.get("kind", "")) == kind and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade(kind, ret)
	for i: int in 20: await process_frame
	var base: Color = await _patch()
	print("PATCH baseline=%.3f,%.3f,%.3f" % [base.r, base.g, base.b])
	var kids: Array = []
	for c in m.get_children():
		if c is Node3D: kids.append(c)
	kids.sort_custom(func(a, b): return String(a.name) < String(b.name))
	for c in kids:
		var was: bool = (c as Node3D).visible
		(c as Node3D).visible = false
		var p: Color = await _patch()
		(c as Node3D).visible = was
		var d: float = absf(p.r - base.r) + absf(p.g - base.g) + absf(p.b - base.b)
		if d > 0.02:
			print("PATCH hide %-22s -> %.3f,%.3f,%.3f  delta=%.3f" % [String(c.name), p.r, p.g, p.b, d])
	quit(0)
