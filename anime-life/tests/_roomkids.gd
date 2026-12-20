# ONE LEVEL DOWN INSIDE A ROOM. Lists every child of the built room, then hides them one at a time and reads a patch of the
# frame, so the mesh that fills the view is named rather than guessed at. AL_KIND picks the room.
extends SceneTree

func _patch() -> Color:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var acc := Color(0, 0, 0, 0); var n := 0
	for y in range(320, 400):
		for x in range(200, 480):
			var c := img.get_pixel(x, y)
			acc.r += c.r; acc.g += c.g; acc.b += c.b; n += 1
	return Color(acc.r / n, acc.g / n, acc.b / n)

func _initialize() -> void:
	var kind := OS.get_environment("AL_KIND")
	if kind == "": kind = "konbini"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ret := Vector3(0.0, 0.0, 3.0)
	for d in m.doors:
		if String(d.get("kind", "")) == kind and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade(kind, ret)
	for i: int in 20: await process_frame
	var room: Node3D = m.interior
	print("ROOMKIDS kind=%s room=%s pos=%s kids=%d player=%s yaw=%.2f" % [kind, String(room.name), str(room.global_position), room.get_child_count(), str(m.player.global_position - room.global_position), m.player.yaw])
	var base: Color = await _patch()
	print("ROOMKIDS baseline=%.3f,%.3f,%.3f" % [base.r, base.g, base.b])
	for c in room.get_children():
		var n3 := c as Node3D
		print("ROOMKIDS child name='%s' class=%s kids=%d local=%s" % [String(c.name), c.get_class(), c.get_child_count(), str(n3.position) if n3 != null else "-"])
	for c in room.get_children():
		if not (c is Node3D): continue
		var was: bool = (c as Node3D).visible
		(c as Node3D).visible = false
		var p: Color = await _patch()
		(c as Node3D).visible = was
		var d: float = absf(p.r - base.r) + absf(p.g - base.g) + absf(p.b - base.b)
		if d > 0.02:
			print("ROOMKIDS HIDE %-26s -> %.3f,%.3f,%.3f delta=%.3f" % [String(c.name), p.r, p.g, p.b, d])
	quit(0)
