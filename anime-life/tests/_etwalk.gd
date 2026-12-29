# REAL PATH INTO AN EAST TOWN HOUSE. The doors live in far_field.et_enter_doors, not in m.doors. This takes the kit-4
# door the game built by itself, puts the player on the street in front of it, walks in with the ordinary forward
# input, and shoots at eye height 1.60 m. No _prebuild_seamless, no _enter_seamless.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var ff = m.get("far_field")
	var want := OS.get_environment("KIT")
	var dr: Dictionary = {}
	for d in ff.get("et_enter_doors"):
		var dd := d as Dictionary
		if String(dd.get("kind", "")) == want: dr = dd; break
	if dr.is_empty(): print("ETWALK no door for %s" % want); quit(); return
	print("ETWALK door kind '%s' p %s org %s side %s" % [want, str(dr.get("p","-")), str(dr.get("org","-")), str(dr.get("side","-"))])
	var p = m.player
	var pp: Array = dr.get("p", [0,0,0])
	var org: Array = dr.get("org", [0,0,0])
	var door := Vector3(float(pp[0]), 0.1, float(pp[2]))
	# the street is on the +z side of the door when the room sits at more negative z
	var out := 1.0 if float(org[2]) < float(pp[2]) else -1.0
	var start := Vector3(door.x, 0.1, door.z + out * 5.0)
	p.teleport(start)
	p.yaw = atan2(-(door.x - start.x), -(door.z - start.z))
	for i: int in 12: await process_frame
	print("ETWALK standing (%.2f, %.2f) yaw %.2f  interior=%s" % [p.global_position.x, p.global_position.z, p.yaw, str(m.get("interior"))])
	Input.action_press("ui_up")
	var f := 0
	while f < 150 and m.get("interior") == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 10: await process_frame
	print("ETWALK frames %d  end (%.2f, %.2f)  interior=%s  inside='%s'" % [f, p.global_position.x, p.global_position.z, str(m.get("interior")), str(m.get("inside_kind"))])
	# walk on into the room, then look ahead, not back at the door
	Input.action_press("ui_up")
	for i: int in 40: await physics_frame
	Input.action_release("ui_up")
	for i: int in 10: await process_frame
	print("ETWALK deeper at (%.2f, %.2f, %.2f)  interior=%s" % [p.global_position.x, p.global_position.y, p.global_position.z, str(m.get("interior"))])
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(p.global_position.x, 1.60, p.global_position.z)
	cam.rotation = Vector3(0, p.yaw, 0)
	for i: int in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/downloads/etwalk_%s.png" % want)
	print("ETWALK shot /downloads/etwalk_%s.png" % want)
	quit()
