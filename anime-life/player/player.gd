extends CharacterBody3D
# Walking player, first person only. Camera at eye height, no own body. Keyboard (arrows, Space to jump) on desktop, touch joystick + jump button on phones.
# World is 1.12x bigger than the player's original size: every length, speed and acceleration of the player is divided by 1.12, so the map data (metres) stays unchanged and all test coordinates remain valid.
const WORLD_SCALE := 1.12
const K := 1.0 / WORLD_SCALE
const SPEED := 5.0 * K
# SPRINT IS DELIBERATELY LEFT CLAMP-BOUND, so do not "fix" it by raising the playback rate. At 7.589 m/s
# (5.0 * 1.7 / 1.12) the run clip would need a rate of about 2.3 to keep its feet on the ground: a 0.36 s cycle
# and 5.6 footfalls a second, which is a cartoon, not a sprint. The run clip's measured authored speed is about
# 3.2-3.4 m/s (see CLIP_AUTHORED_BY_FILE in actors/character.gd), so at sprint the rate clamps at 1.6 and the
# feet skate - visibly, on purpose. Until a longer-stride sprint clip exists, being visibly wrong is more honest
# than being sped up. Do not raise rate_max for it either.
const SPRINT_MUL := 1.7   # Sprint button or Shift
const ACCEL := 48.0 * K        # ground acceleration, m/s2 (full speed in about 0.1 s)
const DECEL := 60.0 * K        # ground braking, m/s2
const AIR_ACCEL := 14.0 * K    # limited steering in the air
const GRAVITY := 24.0 * K
const JUMP_V := 7.2 * K        # apex about 1.08 m, about 0.6 s in the air
const FALL_MAX := 35.0 * K     # terminal fall speed
const COYOTE := 0.12       # still allowed to jump this long after walking off an edge
const JUMP_BUFFER := 0.12  # a jump pressed this early before landing still fires
const EYE := 1.6 * K
const FALL_LIMIT := -30.0  # below this the player is put back at the last safe spot
var cam: Camera3D
var yaw := 0.0
var indoor := false
var touch: Node = null
var pitch := 0.0
var body: Node3D = null    # kept for old callers, never created (first person only)
var skip_frames := 0       # after a teleport the physics server still holds the old transform; skip move_and_slide for 2 steps
var jump_queued := false
var ctl := false          # another script (the bus) moves the player and the camera position; look still works
var _coyote := 0.0
var _buffer := 0.0
var _h := Vector2.ZERO     # intended horizontal velocity; move_and_slide zeroes `velocity` against walls, this keeps the push so curbs and steps get climbed
var _cam_y := 0.0
var _jumping := false
var _step_off := 0.0       # camera drop after a step-up, eases back to 0 so curbs do not pop the view
var _safe := Vector3(0, 0.1, 0)
var _safe_t := 0.0
var _safe_old := Vector3(0, 0.1, 0)   # the safe spot before _safe: >= 0.5 s older, so it is not the ledge the player was sliding off
var riding := false       # inside a moving vehicle (the train): it owns the vertical, so gravity and the fall rescue stay out of it
var fly := false           # dev free flight: no collision, no gravity (Fly button); fly_vert is set by the Up/Down buttons
var fly_vert := 0.0
var sitting := false       # seated on a chair: body parked on it, collider off, look still works; move input stands up
var dancing := ""          # dance clip the player is performing, empty when not dancing (sent to the other player)
var _stand_pos := Vector3.ZERO
const SIT_EYE := 1.15
const GROUND_EYE := 0.8   # sitting on the ground: eye height
var _sit_eye := SIT_EYE
func sit_here() -> void:   # sit anywhere, on the ground where the player stands (first person only)
	if sitting: return
	sit_on(global_position, GROUND_EYE)
func sit_on(seat_xz: Vector3, eye := SIT_EYE) -> void:
	if sitting: return
	_sit_eye = eye
	_stand_pos = global_position; sitting = true
	_cs.set_deferred("disabled", true)
	velocity = Vector3.ZERO; _h = Vector2.ZERO
	global_position = Vector3(seat_xz.x, global_position.y, seat_xz.z)
func stand_up() -> void:
	if not sitting: return
	sitting = false
	_cs.set_deferred("disabled", false)
	teleport(_stand_pos)
var _cs: CollisionShape3D
const FLY_SPEED := 16.0
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE: jump_queued = true
func _ready():
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.3 * K; cap.height = 1.7 * K
	cs.shape = cap; cs.position.y = 0.85 * K; add_child(cs); _cs = cs
	platform_floor_layers = 0; platform_wall_layers = 0  # no moving platforms in this world; stops a stale-platform offset after teleports
	floor_snap_length = 0.45 * K; floor_max_angle = deg_to_rad(50.0); floor_stop_on_slope = true; max_slides = 6
	cam = Camera3D.new(); cam.fov = 60; cam.near = 0.08 * K; cam.far = 600.0; cam.top_level = true; add_child(cam)
	cam.current = true
func teleport(p: Vector3) -> void:
	if sitting: _stand_pos = p   # a jump while seated (map teleport): stand up here, not back where the seat was
	global_position = p; velocity = Vector3.ZERO; _h = Vector2.ZERO; skip_frames = 2; _step_off = 0.0; _cam_y = p.y; _safe = p; _safe_old = p; _safe_t = 0.0
# Carried by the vehicle the player rides in (the train adds its own motion every frame). The body is moved
# without clearing the walk state: teleport() zeroes the input and skips two physics steps, which froze the
# player in the train doorway when the ride carry called it each frame.
func carry(d: Vector3) -> void:
	global_position += d
	_cam_y += d.y
	cam.global_position += d
	_safe = global_position
	_safe_old = global_position
	if sitting: _stand_pos += d   # stand up where the seat is now, not where it was when we sat down (a moving train)

func set_fly(on: bool) -> void:
	fly = on
	_cs.set_deferred("disabled", on)
	velocity = Vector3.ZERO; _h = Vector2.ZERO
	if not on:   # land on whatever is below (ground, roof, deck) so the walker never starts inside geometry
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.5, 0), global_position + Vector3(0, -400, 0))
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		teleport(hit.position + Vector3(0, 0.1, 0) if not hit.is_empty() else Vector3(global_position.x, 0.1, global_position.z))
func request_jump() -> void:
	jump_queued = true
func _physics_process(dt: float) -> void:
	if skip_frames > 0:
		skip_frames -= 1; return
	if sitting:
		if touch != null:
			var lks: Vector2 = touch.take_look(); yaw -= lks.x * 0.006; pitch = clampf(pitch - lks.y * 0.004, -1.35, 1.35)
			touch.take_jump()
			if touch.move.length() > 0.5: stand_up(); return
		if Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down").length() > 0.5: stand_up(); return
		cam.global_position = global_position + Vector3(0, _sit_eye, 0); cam.global_rotation = Vector3(pitch, yaw, 0)
		return
	if ctl:
		if touch != null:
			var lk0: Vector2 = touch.take_look(); yaw -= lk0.x * 0.006; pitch = clampf(pitch - lk0.y * 0.004, -1.35, 1.35)
			touch.take_jump()
		cam.global_rotation = Vector3(pitch, yaw, 0)
		return
	if fly:
		var fv := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
		if touch != null:
			if touch.move.length() > 0.1: fv = touch.move
			var lkf: Vector2 = touch.take_look(); yaw -= lkf.x * 0.006; pitch = clampf(pitch - lkf.y * 0.004, -1.35, 1.35)
			touch.take_jump()
		var fb := Basis.from_euler(Vector3(pitch, yaw, 0))
		global_position += (fb * Vector3(fv.x, 0, fv.y).limit_length(1.0) + Vector3(0, fly_vert, 0)) * FLY_SPEED * dt
		_cam_y = global_position.y
		cam.global_position = global_position + Vector3(0, EYE, 0); cam.global_rotation = Vector3(pitch, yaw, 0)
		return
	var v := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if touch != null:
		if touch.move.length() > 0.1: v = touch.move
		var lk: Vector2 = touch.take_look()
		yaw -= lk.x * 0.006
		pitch = clampf(pitch - lk.y * 0.004, -1.35, 1.35)
		if touch.take_jump(): jump_queued = true
	v = v.limit_length(1.0)
	var dir := Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)
	var on_floor := is_on_floor()
	if riding: on_floor = true      # ground rates and ground braking inside the car; the train sets the height
	var h := _h
	var sprinting: bool = (touch != null and touch.sprint) or Input.is_key_pressed(KEY_SHIFT)
	var want := Vector2(dir.x, dir.z) * SPEED * (SPRINT_MUL if sprinting else 1.0)
	var rate := (ACCEL if want.length() > 0.01 else DECEL) if on_floor else AIR_ACCEL
	h = h.move_toward(want, rate * dt)
	_h = h
	velocity.x = h.x; velocity.z = h.y
	# jump: coyote time after leaving the ground, small buffer before landing
	_coyote = COYOTE if on_floor else maxf(0.0, _coyote - dt)
	_buffer = JUMP_BUFFER if jump_queued else maxf(0.0, _buffer - dt)
	jump_queued = false
	var jumped := false
	if riding:
		velocity.y = 0.0            # no gravity: the car floor is teleported under the player and the train pins him to it
	elif _buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_V; _buffer = 0.0; _coyote = 0.0; jumped = true
	elif on_floor:
		velocity.y = -2.0
	else:
		velocity.y = maxf(velocity.y - GRAVITY * dt, -FALL_MAX)
	floor_snap_length = 0.0 if (jumped or velocity.y > 0.0) else 0.45 * K
	# step-up so the player can climb curbs and seams without stopping. Lift by the smallest height that clears the obstacle (not a fixed 0.4 m),
	# so a 5 cm seam moves the player 5 cm and the camera eases the same amount; a fixed lift made him pop up and drop back (a hop / shake).
	var hmove := Vector3(velocity.x, 0, velocity.z) * dt
	if on_floor and not riding and not jumped and hmove.length() > 0.001 and test_move(global_transform, hmove):
		var lift := 0.0
		# probe a capsule radius ahead, not one frame of travel: the rounded bottom slips past a ledge edge over 7 cm and then slides back off it (stuck at 0.4 m curbs)
		var hprobe := hmove.normalized() * maxf(hmove.length(), 0.3 * K)
		for hh in [0.04, 0.08, 0.12, 0.16, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5]:
			if not test_move(global_transform.translated(Vector3(0, hh * K + 0.03, 0)), hprobe): lift = hh * K + 0.03; break  # +3 cm so the body clears the edge, not skims it
		if lift > 0.0 and not test_move(global_transform, Vector3(0, lift, 0)):
			global_position.y += lift
	move_and_slide()
	if is_on_ceiling() and velocity.y > 0.0: velocity.y = 0.0
	# remember a safe standing spot, and recover from falling out of the world
	if is_on_floor():
		_safe_t += dt
		if _safe_t > 0.5: _safe_old = _safe; _safe = global_position; _safe_t = 0.0
	if global_position.y < FALL_LIMIT and not riding: teleport(_safe_old)
	# camera height follows the body with a short smoothing while walking (curbs, seams, steps never pop the view); direct while airborne
	if jumped: _jumping = true
	elif is_on_floor(): _jumping = false
	if not _jumping and absf(global_position.y - _cam_y) < 0.6: _cam_y = lerpf(_cam_y, global_position.y, 1.0 - exp(-14.0 * dt))
	else: _cam_y = global_position.y
	cam.global_position = Vector3(global_position.x, _cam_y + EYE, global_position.z)
	cam.global_rotation = Vector3(pitch, yaw, 0)
