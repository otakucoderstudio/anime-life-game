# FOUR DIRECTIONS IN HOUSE 4, ONE FRAME EACH, LABELLED. The file says the back wall at Z=3.3341 is complete; the
# frame that showed outdoors did not say which way it was looking. Each direction is shot at eye height 1.60 m with
# far_field on and off, and the whole-frame mean difference says whether outdoors is visible that way. Images saved
# per direction so the wall can be looked at, not inferred.
extends SceneTree
func _mean() -> Array:
	var img: Image = root.get_viewport().get_texture().get_image()
	var n := 0; var r := 0.0; var g := 0.0; var b := 0.0
	for y in range(0, img.get_height(), 9):
		for x in range(0, img.get_width(), 9):
			var c := img.get_pixel(x, y); r += c.r; g += c.g; b += c.b; n += 1
	return [r / n * 255.0, g / n * 255.0, b / n * 255.0]
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == "et_house_4_int" and dr.is_empty(): dr = d
	if dr.is_empty(): print("H4WALLS no door"); quit(); return
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 8: await process_frame
	var room: Node3D = m.get("interior") as Node3D
	if room == null: print("H4WALLS no interior"); quit(); return
	var org: Vector3 = room.global_position
	var ff: Node3D = m.get("far_field") as Node3D
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(org.x, 1.60, org.z)
	var dirs := [["yaw 0    -> -z (back wall, authoring Z +3.3341)", 0.0],
		["yaw PI   -> +z (door side)", PI],
		["yaw PI/2 -> -x", PI / 2.0],
		["yaw -PI/2-> +x", -PI / 2.0]]
	for d in dirs:
		cam.rotation = Vector3(0, d[1], 0)
		for i: int in 6: await process_frame
		ff.visible = true
		for i: int in 4: await process_frame
		var on := _mean()
		ff.visible = false
		for i: int in 4: await process_frame
		var off := _mean()
		ff.visible = true
		var delta: float = abs(on[0] - off[0]) + abs(on[1] - off[1]) + abs(on[2] - off[2])
		var tag := String(d[0]).split(" ")[0] + "_" + String(d[0]).split(" ")[1].replace("/", "")
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/downloads/h4_%s.png" % String(d[0]).split("->")[1].strip_edges().split(" ")[0].replace("/", ""))
		print("H4WALLS %-52s with (%.1f, %.1f, %.1f) without (%.1f, %.1f, %.1f) delta %.1f -> %s" % [d[0], on[0], on[1], on[2], off[0], off[1], off[2], delta, "OUTDOORS VISIBLE" if delta > 12.0 else "closed"])
	print("H4WALLS room org (%.2f, %.2f, %.2f) cam (%.2f, 1.60, %.2f)" % [org.x, org.y, org.z, cam.global_position.x, cam.global_position.z])
	quit()
