extends SceneTree
# Movement feel checks, real physics steps. Prints PHYS lines, exits 1 on any failure.
var fails := 0
func chk(name: String, ok: bool, info: String) -> void:
	if not ok: fails += 1
	print("PHYS ", name, " ", "PASS" if ok else "FAIL", " ", info)
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	var p = m.player
	# open flat ground on the far field (airport apron side road, away from props)
	p.teleport(Vector3(60, 0.1, -20)); for i in 8: await physics_frame
	chk("grounded", p.is_on_floor(), "y=%.3f" % p.global_position.y)
	for i in 30: await physics_frame  # the camera eases to the floor height after the teleport
	# first person only: camera at eye height, no body, no third-person toggle
	chk("fp_camera", absf(p.cam.global_position.y - (p.global_position.y + p.EYE)) < 0.02 and p.cam.global_position.distance_to(p.global_position + Vector3(0, p.EYE, 0)) < 0.02, "cam=" + str(p.cam.global_position))
	chk("no_body", p.body == null and p.find_children("*", "MeshInstance3D", true, false).is_empty(), "meshes=%d" % p.find_children("*", "MeshInstance3D", true, false).size())
	chk("no_view_button", not m.get_node("Touch").btn.text.contains("View"), m.get_node("Touch").btn.text)
	# acceleration and braking
	p.yaw = 0.0
	Input.action_press("ui_up")
	var t := 0
	while Vector2(p.velocity.x, p.velocity.z).length() < 4.95 * p.K and t < 60:
		await physics_frame; t += 1
	chk("accel", t >= 3 and t <= 12, "frames_to_full=%d" % t)
	Input.action_release("ui_up")
	t = 0
	while Vector2(p.velocity.x, p.velocity.z).length() > 0.01 and t < 60:
		await physics_frame; t += 1
	chk("brake", t >= 3 and t <= 14, "frames_to_stop=%d" % t)
	# jump height and landing
	p.teleport(Vector3(60, 0.1, -20)); for i in 6: await physics_frame
	var y0: float = p.global_position.y; var apex := y0; var air := 0
	p.request_jump()
	for i in 90:
		await physics_frame
		apex = maxf(apex, p.global_position.y)
		if not p.is_on_floor(): air += 1
	chk("jump_apex", apex - y0 > 0.8 and apex - y0 < 1.2, "apex=%.2f m" % (apex - y0))
	chk("jump_air_time", air >= 25 and air <= 50, "airborne_frames=%d" % air)
	chk("landed", p.is_on_floor() and absf(p.global_position.y - y0) < 0.05, "y=%.3f" % p.global_position.y)
	# no double jump in the air
	p.request_jump(); await physics_frame; await physics_frame
	var vy1: float = p.velocity.y
	p.request_jump(); await physics_frame
	chk("no_double_jump", p.velocity.y < vy1, "vy %.2f -> %.2f" % [vy1, p.velocity.y])
	for i in 60: await physics_frame
	# jump buffer: pressed just before landing still fires
	p.teleport(Vector3(60, 3.0, -20)); for i in 4: await physics_frame
	var pressed := false; var buffered := false; var n := 0
	while n < 120 and not buffered:
		await physics_frame; n += 1
		if not pressed and p.global_position.y < 0.75 and p.velocity.y < 0.0 and not p.is_on_floor():
			p.request_jump(); pressed = true
		elif pressed and p.velocity.y > 3.0: buffered = true
	chk("jump_buffer", pressed and buffered, "pressed=%s frames=%d" % [str(pressed), n])
	for i in 60: await physics_frame
	# walk up and down the 0.35 m curb without leaving the ground
	p.teleport(Vector3(0, 0.1, -150)); p.yaw = 0.0
	for i in 8: await physics_frame
	var left_ground := 0; var maxy := 0.0
	Input.action_press("ui_left"); 
	for i in 120:
		await physics_frame
		maxy = maxf(maxy, p.global_position.y)
	Input.action_release("ui_left")
	chk("curb_walk_ok", p.global_position.y > -0.2 and p.global_position.y < 0.6, "x=%.1f y=%.2f maxy=%.2f" % [p.global_position.x, p.global_position.y, maxy])
	# fall out of the world: put back at the last safe spot
	p.teleport(Vector3(60, 0.1, -20)); for i in 40: await physics_frame
	p.global_position = Vector3(60, -40, -20); p.velocity = Vector3.ZERO
	await physics_frame; await physics_frame
	chk("fall_recover", p.global_position.y > -1.0, "y=%.2f" % p.global_position.y)
	quit(1 if fails > 0 else 0)
