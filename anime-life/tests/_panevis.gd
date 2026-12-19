# IS THE PANE EVEN ON SCREEN? Paint it magenta, unshaded, and count the pixels that come back magenta. Zero means something
# opaque is in front of it, and that is a different defect from a bad photograph.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 2: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _probe(m, k: String) -> void:
	var ret := Vector3(9.6, 0.1, -4.0)
	for d in m.doors:
		if String(d.get("kind", "")) == k and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade(k, ret)
	for i: int in 8: await process_frame
	var room = m.interior
	if room == null or room._street_panels.is_empty(): print("PANE %-22s none" % k); m.exit_interior(); return
	var win: Array = []
	for h in room._holes:
		if absf((float(h[0]) + float(h[1])) * 0.5 - float(room.door_x)) > 1.0: win = h; break
	var wx: float = (float(win[0]) + float(win[1])) * 0.5
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 60.0
	cam.global_position = room.global_transform * Vector3(wx, 1.55, float(win[3]) + 3.0)
	cam.look_at(room.global_transform * Vector3(wx, 1.45, float(win[3])), Vector3.UP)
	cam.current = true
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	for q in room._street_panels:
		var mi := q as MeshInstance3D
		var mat := mi.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_texture = null
			mat.albedo_color = Color(1, 0, 1)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	for i: int in 6: await process_frame
	await _shot("/tmp/pane_%s.png" % k)
	print("PANE %s shot" % k)
	m.exit_interior()
	for i: int in 3: await process_frame
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	for k in ["cafe", "pharmacy", "phone", "inf3_b_blue_kiosk", "inf3_g_yellow_tin_shop"]:
		await _probe(m, k)
	quit(0)
