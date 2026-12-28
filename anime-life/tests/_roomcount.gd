# ONE ROOM PER PROCESS. The loop version left every room at the same org and the same frame mean, so it measured
# nothing; this enters exactly one door, picked by the KIT environment variable, and prints the room org it actually
# got so the switch can be seen rather than assumed. EYE HEIGHT IS 1.60 m.
extends SceneTree
func _mean_right() -> Array:
	var img: Image = root.get_viewport().get_texture().get_image()
	var x0 := int(img.get_width() * 0.66); var y0 := int(img.get_height() * 0.20); var y1 := int(img.get_height() * 0.90)
	var n := 0; var r := 0.0; var g := 0.0; var b := 0.0
	for y in range(y0, y1, 7):
		for x in range(x0, img.get_width(), 7):
			var c := img.get_pixel(x, y); r += c.r; g += c.g; b += c.b; n += 1
	return [r / n * 255.0, g / n * 255.0, b / n * 255.0]
func _initialize() -> void:
	var want := OS.get_environment("KIT")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == want and dr.is_empty(): dr = d
	if dr.is_empty(): print("ROOMCOUNT %s -> no such door" % want); quit(); return
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 8: await process_frame
	var room: Node3D = m.get("interior") as Node3D
	if room == null: print("ROOMCOUNT %s -> no interior" % want); quit(); return
	var org: Vector3 = room.global_position
	var ff: Node3D = m.get("far_field") as Node3D
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(org.x - 1.54, 1.60, org.z - 1.10)
	cam.rotation = Vector3(0, PI, 0)
	for i: int in 8: await process_frame
	ff.visible = true
	for i: int in 4: await process_frame
	var on := _mean_right()
	ff.visible = false
	for i: int in 4: await process_frame
	var off := _mean_right()
	ff.visible = true
	var delta: float = abs(on[0] - off[0]) + abs(on[1] - off[1]) + abs(on[2] - off[2])
	print("ROOMCOUNT %-20s room org (%.2f, %.2f, %.2f)  cam (%.2f, %.2f, %.2f)  with (%.1f, %.1f, %.1f)  without (%.1f, %.1f, %.1f)  delta %.1f -> %s" % [
		want, org.x, org.y, org.z, cam.global_position.x, cam.global_position.y, cam.global_position.z,
		on[0], on[1], on[2], off[0], off[1], off[2], delta, "OUTDOORS VISIBLE" if delta > 12.0 else "closed"])
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/roomcount_%s.png" % want)
	quit()
