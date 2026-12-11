extends SceneTree
# Third-person rig check. Fixed routes at fixed speeds, and every physics frame it records the camera-to-body
# distance, the body's world position and the sideways part of its travel, so a regression shows up as a number
# that moved rather than as a feel somebody has to notice.
# Prints TP lines and exits 1 on any failure. Rendering is not needed: godot --headless -s tests/thirdperson.gd
#
# THE FIVE ROUTES ARE THE FIVE CASES THAT BREAK. A straight run down an empty street is the case that always works,
# so it is here as the baseline and nothing more. The other four are the ones worth reading:
#   turn90   a right angle at full speed - does the body slide sideways out of the turn
#   kerb     up a 0.35 m kerb - does the camera drop below the body while it climbs
#   wall     a wall behind the character - does the camera come in, or does it pass through the wall
#   stop     stopped dead from a sprint - does the body run past the camera
var fails := 0
var start := Vector3.ZERO   # where the last place() put him, so a route can prove it actually travelled
var p                      # the player (player/player.gd)
var head_len := 0.0        # TP_HEAD, read off the player so this file cannot drift from it
var dist := 0.0            # TP_DIST

func chk(name: String, ok: bool, info: String) -> void:
	if not ok: fails += 1
	print("TP ", name, " ", "PASS" if ok else "FAIL", " ", info)

func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	p = m.player
	head_len = p.TP_HEAD
	dist = p.TP_DIST
	# first person is the default, and the body must not exist there
	chk("default_first_person", not p.third_person and p.body == null, "third_person=%s body=%s" % [p.third_person, p.body])
	chk("first_person_camera", absf(p.cam.global_position.y - (p.global_position.y + p.EYE)) < 0.02, "cam_y=%.3f" % p.cam.global_position.y)
	p.set_third_person(true)
	chk("body_built", p.body != null and p.body.visible, "body=%s" % p.body)

	await straight()
	await turn90()
	await kerb()
	await wall()
	await stop()

	# and back: first person must still be the view it was, with the body gone
	p.set_third_person(false)
	for i in 6: await physics_frame
	chk("back_to_first_person", not p.third_person and not p.body.visible, "visible=%s" % p.body.visible)
	chk("first_person_eye", absf(p.cam.global_position.y - (p.global_position.y + p.EYE)) < 0.02 and p.cam.global_position.distance_to(p.global_position + Vector3(0, p.EYE, 0)) < 0.02, "cam=%s" % p.cam.global_position)
	print("TP RESULT ", "PASS" if fails == 0 else "FAIL %d" % fails)
	quit(0 if fails == 0 else 1)

# ---- sampling ---------------------------------------------------------------------------------------------------
func blank() -> Dictionary:
	return {"frames": 0, "max_d": 0.0, "min_d": 99.0, "max_slide": 0.0, "cam_floor": 99.0, "inside": 0, "body": Vector3.ZERO}

func sample(a: Dictionary) -> void:
	var body: Node3D = p.body
	var head: Vector3 = p.global_position + Vector3(0, head_len, 0)
	var cam: Vector3 = p.cam.global_position
	var d: float = cam.distance_to(head)
	a["frames"] += 1
	a["max_d"] = maxf(a["max_d"], d)
	a["min_d"] = minf(a["min_d"], d)
	a["body"] = body.global_position
	var fwd := Vector3(-sin(body.rotation.y), 0.0, -cos(body.rotation.y))
	var v := Vector3(p.velocity.x, 0.0, p.velocity.z)
	a["max_slide"] = maxf(a["max_slide"], (v - fwd * v.dot(fwd)).length())
	a["cam_floor"] = minf(a["cam_floor"], cam.y - p.global_position.y)
	var q := PhysicsRayQueryParameters3D.create(head, cam)
	q.exclude = [p.get_rid()]
	if not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): a["inside"] += 1

func place(at: Vector3, face: float) -> void:
	Input.action_release("ui_up"); Input.action_release("ui_down")
	Input.action_release("ui_left"); Input.action_release("ui_right")
	p.touch.sprint = false
	p.teleport(at)
	start = at
	p.yaw = face
	p.set_third_person(true)   # re-seat the body's facing on the new yaw; it only turns while he is moving
	p.pitch = 0.0
	for i in 20: await physics_frame   # let the camera ease to the floor and the body settle

func hold(actions: Array, frames: int, a: Dictionary) -> void:
	for act in actions: Input.action_press(act)
	for i in frames:
		await physics_frame
		sample(a)
	for act in actions: Input.action_release(act)

# ---- routes -----------------------------------------------------------------------------------------------------
func straight() -> void:
	await place(Vector3(0, 0.1, -6), 0.0)
	var a := blank()
	await hold(["ui_up"], 90, a)
	var spread: float = a["max_d"] - a["min_d"]
	chk("straight_rigid", spread < 0.02 and a["inside"] == 0, "d=%.3f..%.3f spread=%.3f slide=%.3f inside=%d" % [a["min_d"], a["max_d"], spread, a["max_slide"], a["inside"]])
	chk("straight_no_slide", a["max_slide"] < 0.05, "max_slide=%.3f m/s" % a["max_slide"])
	chk("straight_travelled", a["body"].distance_to(start) > 3.0, "travelled %.2f m in 90 frames at 4.46 m/s" % a["body"].distance_to(start))

func turn90() -> void:
	await place(Vector3(0, 0.1, -6), 0.0)
	var a := blank()
	await hold(["ui_up"], 45, a)
	var before: float = a["max_slide"]
	await hold(["ui_up", "ui_right"], 30, a)
	var during: float = a["max_slide"]
	await hold(["ui_up"], 30, a)
	chk("turn_camera_inside", a["inside"] == 0, "inside=%d of %d frames" % [a["inside"], a["frames"]])
	chk("turn_no_slide", during < 0.5, "sideways travel during the turn %.3f m/s (was %.3f running straight), over %d frames" % [during, before, 30])
	chk("turn_rigid", a["max_d"] - a["min_d"] < 0.02, "d=%.3f..%.3f" % [a["min_d"], a["max_d"]])

func kerb() -> void:
	await place(Vector3(6, 0.1, -20), -PI / 2.0)   # on the road, facing the east pavement
	var y0: float = p.global_position.y
	var a := blank()
	await hold(["ui_up"], 45, a)   # 45 frames at 4.46 m/s stops him on the pavement, not in the shop behind it
	var rise: float = p.global_position.y - y0
	chk("kerb_climbed", rise > 0.15, "body rose %.3f m (road 0.14, pavement 0.35)" % rise)
	chk("kerb_camera_above_feet", a["cam_floor"] > 0.2, "camera lowest %.3f m above the body's feet" % a["cam_floor"])
	chk("kerb_no_inside", a["inside"] == 0, "inside=%d" % a["inside"])

func wall() -> void:
	await place(Vector3(9.6, 0.45, -20), 0.0)   # on the east pavement
	var from := Vector3(9.6, 1.2, -20)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(6, 0, 0))
	var hit = p.get_world_3d().direct_space_state.intersect_ray(q)
	chk("wall_found", not hit.is_empty(), "wall at x=%s" % ("" if hit.is_empty() else "%.2f" % hit.position.x))
	if hit.is_empty(): return
	var wx: float = hit.position.x
	await place(Vector3(wx - 1.9, 0.45, -20), PI / 2.0)   # back to the wall, camera wants to be inside it
	var a := blank()
	await hold([], 30, a)
	chk("wall_camera_comes_in", a["min_d"] < dist - 0.15, "camera held %.3f m from the head, wanted %.3f, wall 1.90 m behind" % [a["min_d"], dist])
	chk("wall_no_inside", a["inside"] == 0, "inside=%d of %d frames" % [a["inside"], a["frames"]])
	chk("wall_body_visible", p.body.visible, "visible=%s at d=%.3f (hides below %.3f)" % [p.body.visible, a["min_d"], p.TP_HIDE])

func stop() -> void:
	await place(Vector3(0, 0.1, -6), 0.0)
	p.touch.sprint = true
	var a := blank()
	await hold(["ui_up"], 60, a)
	var d_at: float = p.cam.global_position.distance_to(p.global_position + Vector3(0, head_len, 0))
	var pos_at: Vector3 = p.body.global_position
	p.touch.sprint = false
	var b := blank()
	for i in 40:
		await physics_frame
		sample(b)
	var overshoot: float = b["max_d"] - d_at
	var slide_after: float = b["body"].distance_to(pos_at)
	chk("stop_no_overshoot", overshoot < 0.02, "distance at release %.3f, worst after %.3f, overshoot %.3f" % [d_at, b["max_d"], overshoot])
	chk("stop_body_stops", slide_after < 0.9, "body travelled %.2f m after the stick was released (braking, not a camera fault)" % slide_after)
