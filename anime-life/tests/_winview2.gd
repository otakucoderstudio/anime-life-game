# WHERE IS THE STREET? Four captures from the pharmacy's window position, with the player standing on the street (before any
# room is built) and again after the room is up. Answers whether the district is there to photograph at all, and in which
# direction, without involving the room's own window code.
extends SceneTree
func _cap(eye: Vector3, dir: Vector3, tag: String) -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(480, 270)
	sv.own_world_3d = false
	sv.world_3d = root.get_world_3d()   # SceneTree has no get_world_3d(): the tree's own Window does
	root.add_child(sv)                   # and SceneTree has no add_child(): children hang off its root
	var cam := Camera3D.new(); cam.fov = 70.0; cam.near = 0.05; cam.far = 600.0
	sv.add_child(cam)
	cam.global_position = eye
	cam.look_at(eye + dir * 10.0, Vector3.UP)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i: int in 4: await process_frame
	var img: Image = sv.get_texture().get_image()
	if img != null and img.get_width() > 0:
		img.save_png("/tmp/wv2_%s.png" % tag)
		var sky := 0; var gnd := 0; var flat := 0; var n := 0
		for y in range(0, img.get_height(), 6):
			for x in range(0, img.get_width(), 6):
				var c := img.get_pixel(x, y); n += 1
				if c.b > c.r + 0.06 and c.b > 0.35: sky += 1
				elif c.g > c.r + 0.04 and c.g > c.b + 0.02: gnd += 1
				else: flat += 1
		print("WV2 %-22s sky %d%% ground %d%% other %d%% mean %.2f" % [tag, sky * 100 / maxi(n, 1), gnd * 100 / maxi(n, 1), flat * 100 / maxi(n, 1), (sky + gnd + flat) > 0 and img.get_pixel(240, 135).v or 0.0])
	sv.queue_free()
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var dr: Dictionary = {}
	for d in m.doors:
		if String(d.get("kind", "")) == "pharmacy": dr = d; break
	if dr.is_empty(): print("WV2 no pharmacy door"); quit(1); return
	var dp := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var rp := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
	var n := (rp - dp); n.y = 0.0; n = n.normalized()
	var t := Vector3(n.z, 0.0, -n.x)
	# the window sits about 1.4 m along the facade from the door, at 1.4 m up
	var eye: Vector3 = dp + t * 1.4 + n * 0.55 + Vector3(0, 1.4, 0)
	# THE PLAYER STANDS ON THE STREET for this pass, which is where they are when the door photograph is taken.
	m.player.global_position = Vector3(rp.x, 0.1, rp.z)
	for i: int in 20: await process_frame
	print("WV2 player at street (%.2f, %.2f), eye (%.2f, %.2f, %.2f), outward %s" % [rp.x, rp.z, eye.x, eye.y, eye.z, str(n)])
	await _cap(eye, n, "street_out")
	await _cap(eye, -n, "street_in")
	await _cap(eye, t, "street_along")
	await _cap(eye, -t, "street_along2")
	quit(0)
