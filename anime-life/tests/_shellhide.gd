# IS THE WALL THE PLAYER SEES THE ROOM'S OR THE SHELL'S? Real path into the house, then the same frame twice: with
# the shell drawn and with it hidden. If the wall goes with the shell, what the player has been looking at from
# inside is the exterior model, and every "the room is closed and furnished" reading has to be said again.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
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
	var want := OS.get_environment("KIT")
	var dr: Dictionary = {}
	for d in ff.get("et_enter_doors"):
		var dd := d as Dictionary
		if String(dd.get("kind", "")) == want: dr = dd; break
	var p = m.player
	var pp: Array = dr.get("p", [0,0,0])
	var door := Vector3(float(pp[0]), 0.1, float(pp[2]))
	p.teleport(Vector3(door.x, 0.1, door.z + 5.0)); p.yaw = 0.0
	for i: int in 10: await process_frame
	Input.action_press("ui_up")
	var f := 0
	while f < 150 and m.get("interior") == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 6: await process_frame
	var room: Node3D = m.get("interior") as Node3D
	var ro: Vector3 = room.global_position
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(ro.x, 1.60, ro.z)
	cam.rotation = Vector3(0, 0, 0)
	for i: int in 8: await process_frame
	var shell: Node3D = null
	for n in m.find_children("et_house_*_v2", "Node3D", true, false):
		if String((n as Node3D).name).contains("_col"): continue
		shell = n as Node3D; break
	print("SHELLHIDE kit %s frames %d inside='%s' shell '%s'" % [want, f, str(m.get("inside_kind")), String(shell.name) if shell != null else "MISSING"])
	await _shot("/downloads/shellhide_%s_with.png" % want)
	var a := _mean()
	if shell != null: shell.visible = false
	for i: int in 6: await process_frame
	await _shot("/downloads/shellhide_%s_without.png" % want)
	var b := _mean()
	print("SHELLHIDE %s frame mean with shell (%.1f, %.1f, %.1f)  without (%.1f, %.1f, %.1f)  delta %.1f" % [want, a[0], a[1], a[2], b[0], b[1], b[2], abs(a[0]-b[0])+abs(a[1]-b[1])+abs(a[2]-b[2])])
	quit()
