# HIDE EACH MESH IN THE ROOM AND READ A PATCH. One level deeper than the node read: the mesh that fills the frame is named.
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
	var base: Color = await _patch()
	print("MP base=%.3f,%.3f,%.3f" % [base.r, base.g, base.b])
	for mi in room.find_children("*", "MeshInstance3D", true, false):
		var was: bool = (mi as MeshInstance3D).visible
		(mi as MeshInstance3D).visible = false
		var p: Color = await _patch()
		(mi as MeshInstance3D).visible = was
		var d: float = absf(p.r - base.r) + absf(p.g - base.g) + absf(p.b - base.b)
		if d > 0.02:
			print("MP HIDE %-30s -> %.3f,%.3f,%.3f delta=%.3f" % [String(mi.name), p.r, p.g, p.b, d])
	quit(0)
