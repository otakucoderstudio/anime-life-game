# THE OUTER ZONES GO AWAY INSIDE A ROOM AND COME BACK OUTSIDE. Enter the phone shop, check, leave, check, and photograph the
# street after leaving so the ground and the sea are still there.
extends SceneTree

func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	print("ZONE outside visible=%s" % str(m.zones.visible))
	var ret := Vector3(0.0, 0.0, 3.0)
	for d in m.doors:
		if String(d.get("kind", "")) == "phone" and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade("phone", ret)
	for i: int in 15: await process_frame
	print("ZONE inside visible=%s inside_kind=%s" % [str(m.zones.visible), m.inside_kind])
	await m._leave_fade()
	for i: int in 20: await process_frame
	print("ZONE back outside visible=%s inside_kind='%s'" % [str(m.zones.visible), m.inside_kind])
	await _shot("/tmp/zone_street.png")
	quit(0)
