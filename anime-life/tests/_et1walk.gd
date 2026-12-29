# KIT 1 ON THE REAL PATH. Its room mesh is cull_mode 0 - faces point outward - so if the room is built on the real
# path and the shell steps aside, the player should see through its walls. This walks in through the game's own door
# trigger and shoots four directions at eye height 1.60 m, with far_field toggled so a sky gap can be told from a wall.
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
	var ff = m.get("far_field")
	var dr: Dictionary = {}
	for d in ff.get("et_enter_doors"):
		var dd := d as Dictionary
		if String(dd.get("kind", "")) == OS.get_environment("KIT"): dr = dd; break
	var p = m.player
	var pp: Array = dr.get("p", [0,0,0])
	var org: Array = dr.get("org", [0,0,0])
	var door := Vector3(float(pp[0]), 0.1, float(pp[2]))
	var start := Vector3(door.x, 0.1, door.z + 5.0)
	p.teleport(start); p.yaw = 0.0
	for i: int in 12: await process_frame
	Input.action_press("ui_up")
	var f := 0
	while f < 150 and m.get("interior") == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 10: await process_frame
	print("ET1WALK door p %s org %s  frames %d  end (%.2f, %.2f)  interior=%s  inside='%s'" % [str(pp), str(org), f, p.global_position.x, p.global_position.z, str(m.get("interior")), str(m.get("inside_kind"))])
	if m.get("interior") == null: quit(); return
	var room: Node3D = m.get("interior") as Node3D
	var ro: Vector3 = room.global_position
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(ro.x, 1.60, ro.z)
	for d in [["-z", 0.0], ["+z", PI], ["-x", PI/2.0], ["+x", -PI/2.0]]:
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
		root.get_viewport().get_texture().get_image().save_png("/downloads/etwalk_%s_%s.png" % [OS.get_environment("KIT"), String(d[0]).replace("/","")])
		print("ET1WALK %-4s delta %.1f -> %s" % [d[0], delta, "OUTDOORS VISIBLE" if delta > 12.0 else "closed"])
	quit()
