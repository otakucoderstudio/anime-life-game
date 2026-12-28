# EYE HEIGHT IS 1.60 m IN EVERY PICTURE HERE. The recorded camera sat at y 0.6 over a floor at 0.500 - 10 cm off
# the tiles - so every judgement built on those frames was made from ankle height.
# Part 1: the same wall seen from OUTSIDE. If it shows from outside and not from inside, the face is single-sided
#         or flipped; if it shows from neither side, the geometry was never built.
# Part 2: every seamless room in East Town gets the same test - frame mean of the right third with far_field on and
#         off. A side that shows outdoors changes when the outdoors is hidden. That is a count, not an opinion.
extends SceneTree
var W := 1600
var H := 900
func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _mean_right() -> Array:
	var img: Image = root.get_viewport().get_texture().get_image()
	var x0 := int(img.get_width() * 0.66); var y0 := int(img.get_height() * 0.20); var y1 := int(img.get_height() * 0.90)
	var n := 0; var r := 0.0; var g := 0.0; var b := 0.0
	for y in range(y0, y1, 7):
		for x in range(x0, img.get_width(), 7):
			var c := img.get_pixel(x, y); r += c.r; g += c.g; b += c.b; n += 1
	return [r / n * 255.0, g / n * 255.0, b / n * 255.0]
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var doors: Array = m.get("doors")
	var kinds: Array = []
	for d in doors:
		var k := String(d.get("kind", ""))
		if k.ends_with("_int") and not kinds.has(k): kinds.append(k)
	print("ROOMOPEN2 seamless room kinds: %s" % str(kinds))
	var ff: Node3D = m.get("far_field") as Node3D
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	for k in kinds:
		var dr: Dictionary = {}
		for d in doors:
			if String(d.get("kind", "")) == String(k): dr = d; break
		if dr.is_empty(): continue
		m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
		for i: int in 6: await process_frame
		var room: Node3D = m.get("interior") as Node3D
		if room == null: print("ROOMOPEN2 %s -> no interior" % k); continue
		var org: Vector3 = room.global_position
		cam.global_position = Vector3(org.x - 1.54, 1.60, org.z - 1.10)
		cam.rotation = Vector3(0, PI, 0)
		for i: int in 6: await process_frame
		ff.visible = true
		for i: int in 4: await process_frame
		var on := _mean_right()
		ff.visible = false
		for i: int in 4: await process_frame
		var off := _mean_right()
		ff.visible = true
		var delta: float = abs(on[0] - off[0]) + abs(on[1] - off[1]) + abs(on[2] - off[2])
		print("ROOMOPEN2 %-22s room org (%.2f, %.2f, %.2f)  right third with outdoors (%.1f, %.1f, %.1f)  without (%.1f, %.1f, %.1f)  delta %.1f  -> %s" % [
			k, org.x, org.y, org.z, on[0], on[1], on[2], off[0], off[1], off[2], delta,
			"OUTDOORS VISIBLE" if delta > 12.0 else "closed"])
		await _shot("/downloads/roomopen_%s.png" % k)
	# part 1: the same wall from outside, eye height
	cam.global_position = Vector3(266.90, 1.60, -102.60)
	cam.rotation = Vector3(0, -PI / 2.0, 0)
	for i: int in 8: await process_frame
	await _shot("/downloads/wall_outside.png")
	print("ROOMOPEN2 outside camera (266.90, 1.60, -102.60) yaw -PI/2 saved /downloads/wall_outside.png")
	quit()
