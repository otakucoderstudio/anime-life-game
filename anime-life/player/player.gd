extends CharacterBody3D
# Walking player, first person or third person. Keyboard (arrows, Space to jump) on desktop, touch joystick + jump button on phones.
# THE TWO VIEWS SHARE ONE MOVEMENT PATH. Every line from the input to move_and_slide() below is the same in both
# modes: yaw is the look direction, the stick or the arrows give a direction in yaw space, and the body is moved by
# the same code. What differs is only the camera solve at the bottom of _physics_process and whether a body mesh is
# drawn. So a change to how the player walks cannot work in one view and not the other - and if you ever need a
# movement change that only makes sense in third person, that is the point to stop and say so, not to fork the code.
# First person is the default and stays one setting away (V on a keyboard, the View button on a phone).
# Sitting, free flight and a script-driven camera (the bus, a driven car) are first person only: those set the camera
# themselves, so the body is hidden rather than left standing in the driver's seat.
# World is 1.12x bigger than the player's original size: every length, speed and acceleration of the player is divided by 1.12, so the map data (metres) stays unchanged and all test coordinates remain valid.
const WORLD_SCALE := 1.12
const K := 1.0 / WORLD_SCALE
const SPEED := 5.0 * K
# SPRINT: at 7.589 m/s (5.0 * 1.7 / 1.12) against a run clip authored at 5.0 m/s the playback rate is 1.518,
# which is inside the run's 0.45-1.6 clamp, so the feet keep up and the cycle runs 0.55 s - about 3.6 footfalls
# a second. That is a fast run, not a cartoon, and it needs no retiming.
# THIS COMMENT USED TO SAY THE OPPOSITE, and the correction matters: it claimed the run clip was authored at
# 3.2-3.4 m/s and that sprint therefore clamped at 1.6 and skated on purpose. Those run numbers were measured by
# ankle separation, which reads about two thirds low on a run, and they have been withdrawn (see the withdrawal
# note in actors/character.gd). There is no skate to leave in on purpose, and the "leave it broken" decision that
# went with it was taken on a number that does not exist. Do not re-derive sprint timing from it.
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
var body: Node3D = null    # the third-person body (actors/character.gd); null until third person is first asked for
var skip_frames := 0       # after a teleport the physics server still holds the old transform; skip move_and_slide for 2 steps
var jump_queued := false
var ctl := false          # another script (the bus) moves the player and the camera position; look still works
var _coyote := 0.0
var _buffer := 0.0
var _h := Vector2.ZERO     # intended horizontal velocity; move_and_slide zeroes `velocity` against walls, this keeps the push so curbs and steps get climbed
var _cam_y := 0.0
var _jumping := false
var _step_off := 0.0       # camera drop after a step-up, eases back to 0 so curbs do not pop the view
var _lifts := 0            # step-ups taken since the last teleport (tests read this)
const STEP_MAX_OUT := 0.5 * K   # outdoor lift ceiling: the pavement kerb is 0.37 m and the mall floor slab 0.40 m
const LEVEL_MAX := 0.1745    # 10 deg: above this the floor is a slope, and move_and_slide climbs it without a lift
var step_max := 0.22            # indoor lift ceiling, world metres: just above the 0.208 m stair riser and below a bed
const STEP_PROBE := [0.04, 0.06, 0.08, 0.10, 0.12, 0.15, 0.18, 0.21, 0.24, 0.28, 0.32, 0.36, 0.40, 0.44]
var _safe := Vector3(0, 0.1, 0)
var _safe_t := 0.0
var _safe_old := Vector3(0, 0.1, 0)   # the safe spot before _safe: >= 0.5 s older, so it is not the ledge the player was sliding off
var riding := false       # inside a moving vehicle (the train): it owns the vertical, so gravity and the fall rescue stay out of it
var fly := false           # dev free flight: no collision, no gravity (Fly button); fly_vert is set by the Up/Down buttons
var fly_vert := 0.0
# Fly ignores collision (set_fly disables the shape), so the world's own bounds have to be enforced here or a player can
# leave the map: the walls that stop a walking player are collision, and fly has none. world/main.gd fills these from
# world/zones.gd, which reads the same data/zones_v3.json the perimeter walls are built from.
var fly_bounds := Rect2()      # x and z of the playable world, world metres; a zero-size rect means no clamp is in force
var fly_wall_top := 0.0        # the top of the perimeter walls, world metres

func _clamp_fly() -> void:
	if fly_bounds.size == Vector2.ZERO: return
	global_position.x = clampf(global_position.x, fly_bounds.position.x + 0.3 * K, fly_bounds.end.x - 0.3 * K)
	global_position.z = clampf(global_position.z, fly_bounds.position.y + 0.3 * K, fly_bounds.end.y - 0.3 * K)
	# the capsule's top is what must stay under the wall, not the player's feet: at the ceiling the capsule still meets
	# the wall box, so no altitude lets him cross a wall the walking game cannot cross
	global_position.y = minf(global_position.y, fly_wall_top - 1.7 * K)
var sitting := false       # seated on a chair: body parked on it, collider off, look still works; move input stands up
var dancing := ""          # dance clip the player is performing, empty when not dancing (sent to the other player)
var _stand_pos := Vector3.ZERO
# THIRD PERSON. The camera trails a point above the player's head, offset to the shoulder so the body is not dead
# centre, and it is pulled in by a single ray rather than allowed to pass through a wall. The numbers are in world
# metres scaled by K like everything else here. Measured from the player's own origin, which is at his feet.
const TP_DIST := 3.2 * K      # how far behind the head the camera sits when nothing is in the way
const TP_HEAD := 1.45 * K     # height of the pivot the camera orbits: just under the eyes, so the head is not in shot
const TP_SHOULDER := 0.32 * K # sideways offset, so the body sits a little left of centre instead of blocking the view
const TP_PAD := 0.18 * K      # clearance kept between the camera and a surface it was pulled in against
const TP_MIN := 0.35 * K      # closest the camera will come; below this the view is inside the body, so it hides instead
const TP_HIDE := 0.95 * K     # closer than this and the body is hidden, so you never see the inside of a head
const TP_TURN := 14.0         # rad/s the body turns to face the way it is travelling (a right angle in about 0.11 s)
const TP_PITCH_LO := -1.15    # how far the third-person camera may swing above and below the pivot (radians)
const TP_PITCH_HI := 0.75
var third_person := false
var _tp_yaw := 0.0            # the body's own facing, which follows travel rather than the look direction
var _tp_clear := TP_DIST      # camera distance actually used last frame, after the wall ray
var tp_dist := TP_DIST        # how far behind the head the camera wants to sit; set_view_distance() moves it
# The camera distance is adjustable at runtime on purpose: 2.857 is what shipped and what the strip was judged on, and
# whether 3.5 or 4.5 reads better on a phone is a question only looking can answer. Quality.cam holds the pick and
# survives a relaunch; nothing here decides it.
func set_view_distance(m: float) -> void:
	tp_dist = clampf(m, 1.5, 8.0)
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
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_V: set_third_person(not third_person)
func _ready():
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.3 * K; cap.height = 1.7 * K
	cs.shape = cap; cs.position.y = 0.85 * K; add_child(cs); _cs = cs
	platform_floor_layers = 0; platform_wall_layers = 0  # no moving platforms in this world; stops a stale-platform offset after teleports
	floor_snap_length = 0.45 * K; floor_max_angle = deg_to_rad(50.0); floor_stop_on_slope = true; max_slides = 8; safe_margin = 0.008
	cam = Camera3D.new(); cam.fov = 60; cam.near = 0.08 * K; cam.far = 600.0; cam.top_level = true; add_child(cam)
	cam.current = true
	_make_blob()
# Switch views. Creates the body the first time it is needed, and refuses (staying in first person) if the body
# model cannot be loaded - a camera behind nothing is worse than the view he had.
func set_third_person(on: bool) -> void:
	if on and body == null and not _make_body():
		third_person = false
		return
	third_person = on
	if body != null:
		body.visible = _tp_active()
		if on: _tp_yaw = yaw

func _make_body() -> bool:
	var ch = load("res://actors/character.gd").new()
	ch.name = "Body"
	add_child(ch)
	if not ch.setup(1.0, "ren"):   # Ren v7; character.gd falls back to player_hero_v3 if the file is missing
		push_warning("player.gd: the body model did not load, staying in first person")
		ch.queue_free()
		return false
	body = ch
	body.rotation.y = _tp_yaw
	return true

# Third person applies to walking only: sitting, free flight and the script-driven camera of a vehicle all place the
# camera themselves, and a body left in shot there would sit inside the seat or inside the driver's own view.
func _tp_active() -> bool:
	return third_person and body != null and not sitting and not ctl and not fly

func teleport(p: Vector3) -> void:
	if sitting: _stand_pos = p   # a jump while seated (map teleport): stand up here, not back where the seat was
	global_position = p; velocity = Vector3.ZERO; _h = Vector2.ZERO; skip_frames = 2; _step_off = 0.0; _cam_y = p.y; _safe = p; _safe_old = p; _safe_t = 0.0; _lifts = 0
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
# What the player is asking for this frame, in world space, before anything collides: the smoothed walk vector.
# Doors use this rather than velocity because a body pressed against a shop wall has zero velocity while it is still
# walking into the doorway, and velocity would also miss the frame where it starts.
func input_dir() -> Vector3:
	return Vector3(_h.x, 0.0, _h.y)

func _physics_process(dt: float) -> void:
	if blob != null: blob.global_position = Vector3(global_position.x, global_position.y + 0.03, global_position.z)
	if body != null: body.visible = _tp_active()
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
		_clamp_fly()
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
	# STEP-UP so the player can climb curbs and seams without stopping. Lift by the smallest height that clears the obstacle
	# (not a fixed height), so a 5 cm seam moves the player 5 cm and the camera eases the same amount; a fixed lift made him
	# pop up and drop back (a hop / shake).
	# TWO CAPS, because the world needs both. Outdoors the pavement kerb is 0.37 m and the mall floor slab 0.40 m, so the lift
	# has to reach past them or the player is stuck at road level. Indoors the tallest thing he must climb is a 0.208 m stair
	# riser, and anything taller is a bed, a counter or a crate that should stay out of reach. The cap alone is not enough:
	# the lift is also refused unless the surface it would put him on is walkable floor.
	var hmove := Vector3(velocity.x, 0, velocity.z) * dt
	# A STEP-UP ONLY APPLIES ON LEVEL GROUND. On a slope move_and_slide already climbs; a lift there is the controller
	# walking the ramp one lift per frame, and at the crest of a ramp the ankle-height probe flies over the surface and
	# reads it as a step, which is how a 35.30 deg stair got three lifts in its last 0.42 m. Standing on a slope, no lift.
	var level := on_floor and (get_floor_normal() as Vector3).angle_to(Vector3.UP) < LEVEL_MAX
	if level and not riding and not jumped and hmove.length() > 0.001 and test_move(global_transform, hmove):
		var lift := 0.0
		var cap: float = step_max if indoor else STEP_MAX_OUT
		# probe a capsule radius ahead, not one frame of travel: the rounded bottom slips past a ledge edge over 7 cm and then slides back off it (stuck at 0.4 m curbs)
		var hprobe := hmove.normalized() * maxf(hmove.length(), 0.3 * K)
		for hh in STEP_PROBE:
			if hh > cap: break
			if not test_move(global_transform.translated(Vector3(0, hh + 0.03, 0)), hprobe): lift = hh + 0.03; break  # +3 cm so the body clears the edge, not skims it
		if lift > 0.0 and not test_move(global_transform, Vector3(0, lift, 0)) and _floor_ahead(lift, hprobe * 1.05) and _is_step(hprobe):
			global_position.y += lift; _lifts += 1
	_block_by_people()
	move_and_slide()
	_bump_props()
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
	if _tp_active():
		_solve_third_person(dt)
	else:
		cam.global_position = Vector3(global_position.x, _cam_y + EYE, global_position.z)
		cam.global_rotation = Vector3(pitch, yaw, 0)

# Is the surface a step-up would put the player on a walkable floor? A ray from just above the landing point, straight down:
# it has to hit something, and that surface's normal has to be inside the player's own floor angle. A wall top, a prop's lid
# or a sloped roof is not a floor, so the lift is refused and he stops against it like any other wall.
# A step, not a slope. A ray straight ahead at ankle height: if what is in the way has a normal inside floor_max_angle the
# player is facing a walkable slope, and move_and_slide climbs that on its own. Lifting there makes the controller ladder up
# any ramp one lift per frame - measured at 71 lifts in half a second on a 35.30 degree stair, which launches the player off
# the top. Only a face steeper than the floor angle is a step worth lifting onto.
func _is_step(hprobe: Vector3) -> bool:
	var p := global_position + Vector3(0, 0.10, 0)
	var q := PhysicsRayQueryParameters3D.create(p, p + hprobe * 1.05)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return true
	return (hit.normal as Vector3).angle_to(Vector3.UP) > floor_max_angle

func _floor_ahead(lift: float, hprobe: Vector3) -> bool:
	var p := global_position + Vector3(0, lift + 0.06, 0) + hprobe
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -0.30, 0))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return false
	return (hit.normal as Vector3).angle_to(Vector3.UP) <= floor_max_angle

# The body follows travel, not the look direction: a character that strafes sideways down a street looks like a
# mannequin on a trolley. The clip is played at the part of the travel that lies along the body's own forward, so the
# feet keep up with the ground they can actually cover; the sideways part of a hard turn is the only slide left, and
# it lasts as long as the turn does.
const PERSON_R := 0.26
var _bp_dbg := 0
func _block_by_people() -> void:
	if OS.get_environment("AL_NOPEOPLE") == "1": return
	var mv := Vector3(velocity.x, 0.0, velocity.z)
	if mv.length() < 0.05: return
	var dir := mv.normalized()
	var mine := 0.30
	for n in get_tree().get_nodes_in_group("people"):
		var o := n as Node3D
		if o == null or o == body or o.is_ancestor_of(self): continue
		var d: Vector3 = global_position - o.global_position; d.y = 0.0
		var dist := d.length()
		var need: float = PERSON_R + mine
		if dist >= need + 0.15 or dist < 0.001: continue
		var to: Vector3 = -d.normalized()          # from the player towards the person
		if dir.dot(to) <= 0.0: continue            # walking away from them: nothing to block
		var vn: float = velocity.dot(to)
		if vn > 0.0: velocity -= to * vn           # stop closing the gap, keep the sideways part: he slides past
		if dist < need: global_position += d.normalized() * (need - dist)

# Loose objects (world/props.gd). move_and_slide stops the player against a RigidBody3D and the body never learns it was
# touched, so the push has to be applied here from the contacts it just slid along. The impulse carries the player's own
# speed, capped, so a walk nudges a can and a run sends it off the counter - and a prop that is already asleep is woken
# by the bump instead of being ignored.
func _bump_props() -> void:
	if get_slide_collision_count() == 0: return
	var sp := Vector2(velocity.x, velocity.z).length()
	if sp < 0.25: return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var rb := c.get_collider() as RigidBody3D
		if rb == null or not rb.has_meta("prop"): continue
		var d: Vector3 = -c.get_normal(); d.y = 0.0
		if d.length() < 0.001: continue
		d = d.normalized()
		var j: float = clampf(sp * 0.35, 0.2, 1.6) * rb.mass
		rb.sleeping = false
		rb.apply_central_impulse(d * j + Vector3(0, j * 0.12, 0))
		rb.apply_torque_impulse(Vector3(d.z, 0.0, -d.x) * j * 0.06)

func _sync_body(dt: float) -> void:
	if body == null: return
	var want := Vector2(_h.x, _h.y)
	if want.length() > 0.05:
		var step := wrapf(atan2(-want.x, -want.y) - _tp_yaw, -PI, PI)   # a real rate, not a fraction per frame
		_tp_yaw = wrapf(_tp_yaw + clampf(step, -TP_TURN * dt, TP_TURN * dt), -PI, PI)
	body.rotation.y = _tp_yaw
	var fwd := Vector2(-sin(_tp_yaw), -cos(_tp_yaw))
	body.animate(Vector2(velocity.x, velocity.z).dot(fwd), dt)

func _solve_third_person(dt: float) -> void:
	_sync_body(dt)
	var p := clampf(pitch, TP_PITCH_LO, TP_PITCH_HI)   # the third-person camera stops before it reaches the ground
	var pivot := Vector3(global_position.x, _cam_y + TP_HEAD, global_position.z)
	var back: Vector3 = Basis.from_euler(Vector3(p, yaw, 0)) * Vector3(TP_SHOULDER, 0.0, tp_dist)
	var want := pivot + back
	var d := tp_dist
	# One ray from the head to where the camera wants to be: whatever it hits is a wall, a roof or the ground, and the
	# camera comes in to just short of it instead of passing through. This is what stops the view leaving the street.
	var q := PhysicsRayQueryParameters3D.create(pivot, want)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty(): d = clampf(pivot.distance_to(hit.position) - TP_PAD, TP_MIN, tp_dist)
	_tp_clear = d
	cam.global_position = pivot + back.normalized() * d
	cam.global_rotation = Vector3(p, yaw, 0)
	body.visible = d > TP_HIDE


# --- contact darkening at the feet -------------------------------------------------------------
# A multiply-blended radial quad under the player. The target is the Honor X6c, so this is a blob
# rather than SSAO: one unshaded quad, one draw call, no depth buffer read, and it does the one job
# that matters at this scale, which is telling the eye the feet are on the ground.
var blob: MeshInstance3D

func _make_blob() -> void:
	if not bool(Quality.cfg().get("contact_shadow", false)): return
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128; gt.height = 128
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 1.0), Color(0, 0, 0, 0.7), Color(1, 1, 1, 0)])
	gt.gradient = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = gt
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	blob = MeshInstance3D.new(); blob.name = "ContactShadow"
	var pm := PlaneMesh.new(); pm.size = Vector2(0.6, 0.6)
	blob.mesh = pm
	blob.material_override = m
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.top_level = true
	add_child(blob)
