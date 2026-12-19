# WHAT THE DOOR PHOTOGRAPH ACTUALLY PHOTOGRAPHS, per room. Same camera as main.gd _snap_door_view (from the return point on
# the street, looking at the door), captured for six reachable rooms, with the player standing on the street.
extends SceneTree
func _cap(eye: Vector3, yaw: float, tag: String) -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(480, 270)
	sv.own_world_3d = false
	sv.world_3d = root.world_3d
	root.add_child(sv)
	var cam := Camera3D.new(); cam.fov = 70.0; cam.near = 0.05; cam.far = 600.0
	sv.add_child(cam)
	cam.global_position = eye
	cam.global_rotation = Vector3(-0.04, yaw, 0.0)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i: int in 4: await process_frame
	var img: Image = sv.get_texture().get_image()
	if img != null and img.get_width() > 0:
		img.save_png("/tmp/dv_%s.png" % tag)
		var sky := 0; var gnd := 0; var flat := 0; var n := 0
		for y in range(0, img.get_height(), 5):
			for x in range(0, img.get_width(), 5):
				var c := img.get_pixel(x, y); n += 1
				if c.b > c.r + 0.06 and c.b > 0.35: sky += 1
				elif c.g > c.r + 0.04 and c.g > c.b + 0.02: gnd += 1
				else: flat += 1
		print("DOORVIEW %-22s sky %3d%% ground %3d%% other %3d%%  mean luma %.2f" % [tag, sky * 100 / maxi(n, 1), gnd * 100 / maxi(n, 1), flat * 100 / maxi(n, 1), img.get_pixel(img.get_width() / 2, img.get_height() / 2).v])
	sv.queue_free()
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	for k in ["cafe", "bakery", "pharmacy", "phone", "inf3_b_blue_kiosk", "inf3_g_yellow_tin_shop"]:
		var dr: Dictionary = {}
		for d in m.doors:
			if String(d.get("kind", "")) == k: dr = d; break
		if dr.is_empty(): print("DOORVIEW %s no door" % k); continue
		var dp := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
		var rp := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
		m.player.global_position = Vector3(rp.x, 0.1, rp.z)
		for i: int in 14: await process_frame
		var yaw: float = atan2(-(dp - rp).x, -(dp - rp).z) + PI
		await _cap(Vector3(rp.x, 1.65, rp.z), yaw, k)
	quit(0)
