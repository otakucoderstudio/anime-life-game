# WHICH NODE DRAWS THE GREEN MASS. Hide one top-level node of the world at a time inside the phone shop and count the green
# pixels in the frame, so the thing is named instead of guessed.
extends SceneTree

func _green_frac() -> float:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var w := img.get_width(); var h := img.get_height()
	var n := 0; var g := 0
	for y in range(0, h, 4):
		for x in range(0, w, 4):
			var c := img.get_pixel(x, y)
			n += 1
			if c.g > 0.12 and c.g > c.r * 1.35 and c.g > c.b * 1.35:
				g += 1
	return float(g) / float(maxi(1, n))

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ret := Vector3(0.0, 0.0, 3.0)
	for d in m.doors:
		if String(d.get("kind", "")) == "phone" and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade("phone", ret)
	for i: int in 20: await process_frame
	var base: float = await _green_frac()
	print("GREEN baseline=%.4f" % base)
	var kids: Array = []
	for c in m.get_children():
		if c is Node3D: kids.append(c)
	kids.sort_custom(func(a, b): return String(a.name) < String(b.name))
	for c in kids:
		var was: bool = (c as Node3D).visible
		(c as Node3D).visible = false
		var f: float = await _green_frac()
		(c as Node3D).visible = was
		print("GREEN hide %-20s -> %.4f (delta %.4f)" % [String(c.name), f, f - base])
	quit(0)
