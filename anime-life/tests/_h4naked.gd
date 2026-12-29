# HOUSE 4 WITH ITS SHELL HIDDEN. Every earlier house-4 frame had the district shell drawn, so a "closed" wall may have
# been the shell's face rather than the room's. This hides the shell and repeats the four directions: whatever still
# reads closed is the room's own wall, and whatever shows outdoors was only ever the shell.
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
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 8: await process_frame
	var room: Node3D = m.get("interior") as Node3D
	var org: Vector3 = room.global_position
	var ff: Node3D = m.get("far_field") as Node3D
	var shell: Node3D = m.find_child("et_house_4_green_bungalow_v2", true, false) as Node3D
	print("H4NAKED shell found=%s  (hidden now)" % str(shell != null))
	if shell != null: shell.visible = false
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(org.x, 1.60, org.z)
	for d in [["-z back wall", 0.0], ["+z door side", PI], ["-x", PI/2.0], ["+x", -PI/2.0]]:
		cam.rotation = Vector3(0, d[1], 0)
		for i: int in 6: await process_frame
		ff.visible = true
		for i: int in 4: await process_frame
		var on := _mean()
		ff.visible = false
		for i: int in 4: await process_frame
		var off := _mean()
		ff.visible = true
		var delta: float = abs(on[0]-off[0]) + abs(on[1]-off[1]) + abs(on[2]-off[2])
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/downloads/h4naked_%s.png" % String(d[0]).split(" ")[0].replace("/", ""))
		print("H4NAKED %-14s delta %.1f -> %s" % [d[0], delta, "OUTDOORS VISIBLE" if delta > 12.0 else "closed by the room"])
	quit()
