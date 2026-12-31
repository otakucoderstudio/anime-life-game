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
# FOOT GAP. The capsule bottom is the body origin, but a CharacterBody3D does not always rest exactly on the surface
# that carries it: after a climb resolves a contact it can sit one safe_margin above it - measured 0.0073 m at margin
# 0.008 on the district landing, against 0.00000 on flat ground and 0.00014 to 0.00037 in a seamless room. The gap is
# therefore NOT a constant and NOT a standing height; it is a residual of how the contact was resolved. So the model is
# drawn down by the gap the body actually has, but only when that gap is worth correcting (FOOT_GAP_MIN) and only
# eased in over FOOT_GAP_SMOOTH, so the correction never arrives as a step.
const FOOT_GAP_MIN := 0.003       # below this the gap is invisible; do not draw a correction for it
const FOOT_GAP_SMOOTH := 0.15     # seconds to ease the drawn offset to its target
const FOOT_GAP_MAX := 0.008       # a resting gap can never exceed safe_margin; a bigger one is a mid-transition sample
# ANALOG PACE. The stick's deflection sets the speed, not a button: the inner part of the throw is a walk, the outer
# part blends up to the run, and there is no step anywhere in the curve. WALK_SPEED is the residents' pace,
# 1.4773 m/s (5.3 km/h) at 1.12 world scale as the actors table has it; the run is SPEED, unchanged. If the walk
# needs to be faster or slower this is the one constant to change - nothing else carries a walk number.
const WALK_SPEED := 1.4773
# STICK_WALK_ZONE is the deflection up to which the throw covers the whole walk range. Past it the pace blends from
# walk to run, so the transition is a ramp rather than an edge, and a full deflection is the run.
const STICK_WALK_ZONE := 0.60
const ACCEL := 48.0 * K        # ground acceleration, m/s2 (full speed in about 0.1 s)
const DECEL := 60.0 * K        # ground braking, m/s2
const AIR_ACCEL := 14.0 * K    # limited steering in the air
const GRAVITY := 24.0 * K
const JUMP_V := 7.2 * K        # apex 1.08 * K = 0.9643 m at K 0.8929 (v^2 / 2g; both constants carry K), about 0.6 s in the air
const FALL_MAX := 35.0 * K     # terminal fall speed
const COYOTE := 0.12       # still allowed to jump this long after walking off an edge
const JUMP_BUFFER := 0.12  # a jump pressed this early before landing still fires
const EYE := 1.6 * K
const FALL_LIMIT := -30.0  # below this the player is put back at the last safe spot

# THE PACE CURVE. Deflection 0 is a standstill, the inner STICK_WALK_ZONE fills the walk range smoothly, and the rest
# of the throw ramps from the walk to the run. smoothstep on both segments means the speed and its rate of change are
# continuous at the zone boundary, so there is no step to feel at the walk/run transition.
func _pace_for(mag: float) -> float:
	var m: float = clampf(mag, 0.0, 1.0)
	if m <= STICK_WALK_ZONE:
		return WALK_SPEED * smoothstep(0.0, STICK_WALK_ZONE, m)
	return lerpf(WALK_SPEED, SPEED, smoothstep(STICK_WALK_ZONE, 1.0, m))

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
var _foot_off := 0.0
var _foot_target := 0.0   # the offset the drawn feet are easing toward
var _foot_surface := 0.0  # the surface y the current target was measured against
var _was_on_floor := false
var _foot_settle := 0.0    # seconds on this surface since the target was last sampled     # drawn offset that puts the feet on the surface (never more than FOOT_GAP_MAX)
var _h := Vector2.ZERO     # intended horizontal velocity; move_and_slide zeroes `velocity` against walls, this keeps the push so curbs and steps get climbed
var _cam_y := 0.0
var _jumping := false
var _step_off := 0.0       # camera drop after a step-up, eases back to 0 so curbs do not pop the view
var _lifts := 0            # step-ups taken since the last teleport (tests read this)
# CONTINUOUS CLIMB. No pace constant lives here: the climb's horizontal and vertical rates are derived from the
# obstruction the body is actually blocked by (its rise over its run), so the same code produces this flight's
# 0.788502 / 0.615032 by itself and produces a doorstep's or a kerb's ratio on a doorstep or a kerb.
var _climbing := false
var _climb_dir := Vector3.ZERO
var _climb_pre := Transform3D()
var _climb_pre_pos := Vector3.ZERO
var _climb_y0 := 0.0         # height the climb armed at
var _climb_rise := 0.0       # riser this climb is climbing (derived from the obstruction, not assumed)
var _climb_run := 0.0        # how far forward the obstruction's top extends (derived the same way)
var _climb_ticks := 0        # consecutive physics frames spent climbing (tests read this)
var _climb_candidates := 0  # ticks on which the arm condition held and was evaluated (a candidate, not an arm)
var _climb_arms := 0        # times the climb actually armed (tests read this)
var _climb_arm_skips := 0   # arm frames whose extra move was refused because the body was still travelling
var _climb_touch := 0        # physics frames while climbing that had a slide contact (tests read this)
var _climb_gap_min := 999.0  # closest the capsule came to a face while climbing, m (tests read this)
var _lift_deferrals := 0
var _probe_hit: bool = false   # did the cap probe find a floor under the body, or fall back to the feet
var _probe_base: float = 0.0   # the floor height it found
var _probe_src: String = ""     # where that height came from: the solver's floor contact, the ray, or the feet     # step-ups the lift stood down for because the climb had a candidate (tests read this)
# THE CLIMB'S ARRIVAL EPSILON. NOT the step-up's STEP_CLEAR, and the two must never be merged again. The climb walks
# onto a tread and has to stop at the tread top; the lift teleports and needs 3 cm of air to clear the edge. Inheriting
# the lift's 3 cm made the climb rise 3 cm past every tread and drop back 0.0243 m over three frames, an 8-tick cycle
# against the 6 it has without it (measured). This number is only a termination margin: the disarm test runs at the
# start of a frame and the last frame's vertical is clamped to the remaining rise, so the body arrives at the top to
# within float error and the collision's own shortfall, and a strict >= against the tread top can sit a hair short and
# never disarm. The measured residual is 0.0007 m and float32 error at the flight's 3.4 m top is 2e-7 m, so 0.001 m
# clears both by an order of magnitude, and it is 1/195 of the 0.195 m riser, so it can never swallow a step.
const CLIMB_ARRIVAL_EPS := 0.001
const STEP_MAX_OUT := 0.5 * K   # outdoor lift ceiling: the pavement kerb is 0.37 m and the mall floor slab 0.40 m
const LEVEL_MAX := 0.1745    # 10 deg: above this the floor is a slope, and move_and_slide climbs it without a lift
var step_max := 0.22            # indoor lift ceiling, world metres: just above the 0.208 m stair riser and below a bed
# THE SHORTEST SWEEP THAT ARMS A STEP-UP. A distance, not a frame, so the arming does not depend on the tick rate. It has to
# clear the gap a stopped capsule leaves: pressed against the 0.195 m plinth riser the rounded bottom rests with the nearest
# point of the sphere 6.1 mm from the face and 16 mm from the riser's top edge, and test_move there only reports blocked at a
# 3 cm sweep, so anything under 3 cm never arms. 4 cm arms, and at 60 Hz a walk frame is 7.4 cm, which is longer and wins.
const ARM_SWEEP := 0.04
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
	# THE PLAYER KEEPS ITS OWN BLOB. character.gd now builds a contact blob for every body (#624), and the player's body
	# is one of them - so without this the player stood on two stacked quads and went twice as dark as a resident.
	# The player's own blob is the one that tracks his feet every frame, so the body's copy is the one to drop.
	var body_blob: Node = ch.get_node_or_null("ContactShadow")
	if body_blob != null: body_blob.queue_free()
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
	# Direction from the stick, PACE from its deflection: the vector is normalised so the curve below decides the
	# speed rather than the raw magnitude, which would otherwise double up with it.
	var dirv := Vector3(dir.x, 0.0, dir.z)
	var dnorm := dirv.normalized() if dirv.length() > 0.0001 else Vector3.ZERO
	var want := Vector2(dnorm.x, dnorm.z) * _pace_for(v.length()) * (SPRINT_MUL if sprinting else 1.0)
	var rate := (ACCEL if want.length() > 0.01 else DECEL) if on_floor else AIR_ACCEL
	h = h.move_toward(want, rate * dt)
	_h = h
	velocity.x = h.x; velocity.z = h.y
	# jump: coyote time after leaving the ground, small buffer before landing
	_coyote = COYOTE if on_floor else maxf(0.0, _coyote - dt)
	_buffer = JUMP_BUFFER if jump_queued else maxf(0.0, _buffer - dt)
	jump_queued = false
	var jumped := false
	# THE CLIMB'S OWN VELOCITY. While climbing, the body advances along the incline at the pace the geometry gives
	# it, scaled by the speed the player is asking for, so a sprint climbs in the same number of frames it walks.
	# It is a velocity handed to move_and_slide, so every collision still applies; nothing here assigns a position.
	var climb_h := 0.0
	var climb_v := 0.0
	if _climbing and h.length() > 0.01 and _climb_dir != Vector3.ZERO and _climb_run > 0.0001 and _climb_rise > 0.0001:
		# THE RATIO IS THE OBSTRUCTION'S OWN GEOMETRY, measured this frame when the climb armed: its height over
		# how far forward its top extends. On a 0.195 riser over a 0.250 tread that is horizontal 0.788502 x the
		# asked speed and vertical 0.615032 x the asked speed with nothing typed in, and a doorstep or a kerb
		# gets its own ratio instead of this flight's.
		var _hyp: float = sqrt(_climb_run * _climb_run + _climb_rise * _climb_rise)
		climb_h = h.length() * (_climb_run / _hyp)
		climb_v = h.length() * (_climb_rise / _hyp)
		# STOP AT THE TOP, NOT A FRAME PAST IT. The disarm test runs at the start of the frame, so a full frame of
		# rise (0.0447 m) carried the body past the tread and left it 0.0370 m in the air, to fall back for four
		# ticks. Scale the last frame's vertical to land exactly on the top instead of overshooting it.
		var _rem: float = (_climb_y0 + _climb_rise) - global_position.y
		if climb_v * dt > _rem: climb_v = maxf(_rem / dt, 0.0)
		velocity = Vector3(_climb_dir.x * climb_h, climb_v, _climb_dir.z * climb_h)
		floor_snap_length = 0.0
		_climb_ticks += 1
	if climb_h > 0.0:
		velocity.y = climb_v   # the climb owns the vertical this frame: no gravity, no floor snap
	elif riding:
		velocity.y = 0.0            # no gravity: the car floor is teleported under the player and the train pins him to it
	elif _buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_V; _buffer = 0.0; _coyote = 0.0; jumped = true
	elif on_floor:
		# THE STICK FORCE, and it is load bearing. The climb hands the solver a body in contact with the tread rather
		# than a body in air, so something has to press the body onto the surface. With this at 0.0 the body oscillated
		# between +0.0059 and -0.0946 on alternate frames while blocked at a counter, ending 9.5 cm inside the floor;
		# with -2.0 it ends at -0.002. The earlier climb hid it, because ending 3 cm above the tread left the fall to
		# ground the body.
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
	# ARM ON INTENT, NOT ON THIS FRAME'S TRAVEL. This test used to ask whether one frame of travel was reported blocked,
	# so the lift only armed when a single frame was long enough to reach the face in one step: at 60 Hz a 0.0744 m frame
	# was, at 240 Hz an 0.0186 m frame was not, and once move_and_slide had zeroed the velocity against the face the push
	# was gone, so the stairs could not be climbed at all at the finer rate. The push is now the direction the player is
	# asking for (the ramped intent _h, which move_and_slide does not zero, falling back to the remaining velocity), swept
	# at least ARM_SWEEP - a distance, not a frame - and the lift arms only where the ankle probe one capsule radius ahead
	# meets a face steeper than the floor angle. The lift below it derives the place to stand, asks whether the capsule
	# is free there and standing on floor, and moves the body only when both hold.
	var push := Vector3(h.x, 0.0, h.y)
	if push.length() < 0.001: push = hmove
	var hprobe := Vector3.ZERO
	if push.length() > 0.0001: hprobe = push.normalized() * 0.3 * K
	if level and not riding and not jumped and hprobe != Vector3.ZERO \
			and test_move(global_transform, hprobe.normalized() * maxf(hmove.length(), ARM_SWEEP)) and _is_step(hprobe):
		var cap: float = step_max if indoor else STEP_MAX_OUT
		# DERIVE THE DESTINATION, DO NOT SEARCH FOR IT. The old loop walked a ladder of lift heights with a swept capsule
		# and took the first that reported clear. That is a search over a body in motion, and the sweep clips the corner of
		# the riser even where the destination itself is free: measured on the 0.1950 riser over a 0.3000 tread, test_move
		# reported blocked at every lift height while a shape query with the capsule at that same destination found nothing
		# at every lift at or above 0.21. What a step-up needs is a place to stand, so this derives that place from the face
		# it is facing and asks one question of it: is the capsule free there, and standing on floor. No path is validated.
		# A wall proves the destination test is enough: its top is above the cap, the lift is refused, and the walker stops
		# against it exactly as before (fix7 WALL and CEILING are the controls).
		_dest_reason = "unarmed"
		var dest := _derive_step(hprobe, cap)
		_last_dest = dest
		var climb_candidate := false
		if dest == STEP_NONE:
			_last_dest_free = false
		else:
			var free_here: bool = _dest_free(dest, _last_rise)
			var floor_here: bool = _floor_at(dest)
			if not free_here: _dest_reason = "dest_blocked"
			elif not floor_here: _dest_reason = "no_floor"
			else: _dest_reason = "ok"
			_last_dest_free = free_here and floor_here
			# THE LIFT STANDS DOWN ONLY WHEN THE CLIMB HAS A PRE-MOVE CANDIDATE FOR THIS STEP: a face worth climbing
			# (level, _is_step and a blocked sweep are already tested above), a derived landing, a rise the climb will
			# take, and floor under that landing. NOT "a real riser": the fallback has to stay available unless the
			# climb has actually claimed the step, because a body that stalls on a staircase is worse than a body the
			# lift teleported up it. The stand-downs are counted so a step the climb then declines is visible instead
			# of silent.
			climb_candidate = floor_here and _last_rise > 0.005
		if _last_dest_free and climb_candidate:
			_lift_deferrals += 1
		if _last_dest_free and not _climbing and not climb_candidate:
			global_position = dest; _lifts += 1
			floor_snap_length = 0.0
	_climb_pre = global_transform
	_climb_pre_pos = global_position
	_block_by_people()
	move_and_slide()
	_bump_props()
	# ARM ON A REAL BLOCK, DISARM WHEN THE FACE IS GONE. The test is the player's OWN move: how far the body
	# actually travelled horizontally this frame against how far the player asked it to travel. A face merely in
	# reach is not a block, and nothing the climb itself moves is measured here, so the climb cannot re-arm itself.
	var moved_h: float = Vector2(global_position.x - _climb_pre_pos.x, global_position.z - _climb_pre_pos.z).length()
	if _climbing:
		for i3 in get_slide_collision_count():
			var c3: KinematicCollision3D = get_slide_collision(i3)
			_climb_touch += 1
			_climb_gap_min = minf(_climb_gap_min, (c3.get_position() - global_position).length() - 0.3 * K)
		# ONE RISER PER CLIMB. The climb stops when the body has risen the riser it armed on, so it cannot carry the
		# body past a tread it should be standing on, and it stops if the player stops asking or it runs too long.
		if h.length() <= 0.01 or global_position.y >= _climb_y0 + _climb_rise - CLIMB_ARRIVAL_EPS or _climb_ticks > 40:
			_climbing = false
			# THE RISE ENDS WITH THE CLIMB. The climb hands the body an upward velocity, and leaving it behind makes
			# the body coast above the top it just reached: on a box that is the 0.199 m hop above a 0.42 crate. The
			# flight hides it because the next riser is one tread away and the coast is absorbed.
			velocity.y = minf(velocity.y, 0.0)
	else:
		var asked: float = hmove.length()
		# ARMED ON APPROACH AS WELL AS ON BLOCK, and the approach arm is gated by the same boundary rule: there
		# must be a derived landing point and floor under it, or a plain wall would make the body rise. Lifting
		# before the face is reached is what makes the rise and the advance concurrent instead of sequential.
		var _blocked_now: bool = moved_h < 0.5 * asked and test_move(_climb_pre, hmove.normalized() * maxf(asked, ARM_SWEEP))
		var _approaching: bool = test_move(_climb_pre, hmove.normalized() * (0.3 * K)) \
				and Vector2(global_position.x - _climb_pre_pos.x, global_position.z - _climb_pre_pos.z).length() > 0.0001
		if level and asked > 0.0005 and hprobe != Vector3.ZERO and (_blocked_now or _approaching) and _is_step(hprobe):
			var _d: Vector3 = _derive_step(hprobe, step_max if indoor else STEP_MAX_OUT)
			# THE TOP ENDS THE MOTION. The climb is measured against the obstruction's own top, and it refuses to
			# arm at all when the body already stands at or above that top, which is what fired a third arm and
			# carried the body 0.199 m into the air above a 0.42 crate.
			# THE RISE ENDS AT THE TREAD, NOT AT THE LIFT'S DESTINATION. _d carries STEP_CLEAR because a teleport needs
			# air over the edge; a walk does not, and measuring the climb's rise to _d.y made it climb 3 cm past the
			# tread. _last_rise is the tread top minus the body, measured by the same derivation.
			var _rise_left: float = _last_rise if _d != STEP_NONE else 0.0
			if _d != STEP_NONE and _rise_left > 0.005 and _floor_at(_d):
				_climbing = true
				_climb_dir = hprobe.normalized()
				_climb_y0 = global_position.y
				_climb_rise = _rise_left
				_climb_run = Vector2(_d.x - global_position.x, _d.z - global_position.z).length()
				_climb_ticks = 0
				_climb_arms += 1
				# THE ARM APPLIES THIS FRAME. The climb block runs earlier in _physics_process than this arm test,
				# so an armed climb used to wait a frame before it was given a velocity and the body stood still
				# for one tick on every tread (measured: identical consecutive samples at 277, 287, 297 ... one per
				# tread). Hand it the same velocity here, on the frame it arms.
				var _hyp2: float = sqrt(_climb_run * _climb_run + _climb_rise * _climb_rise)
				var _ch2: float = h.length() * (_climb_run / _hyp2)
				var _cv2: float = h.length() * (_climb_rise / _hyp2)
				if _cv2 * dt > _climb_rise: _cv2 = maxf(_climb_rise / dt, 0.0)
				velocity = Vector3(_climb_dir.x * _ch2, _cv2, _climb_dir.z * _ch2)
				floor_snap_length = 0.0
				_climb_ticks = 1
				# THE ARM IS EVALUATED AFTER THIS FRAME'S move_and_slide (it runs above, before this block), so the velocity set
				# above cannot act until the next frame and the tread pays one dead frame. Spend that frame on the
				# climb instead: the pre-arm move was ~0 (the riser face had stopped the body), so this second call
				# carries the climb and nothing is integrated twice.
				# GUARD, in the code rather than in the run: the extra move is only safe when the frame's own move was
				# not a free walk. A full walking tick is 0.0744 m; if the body moved at least that, it was travelling
				# when it armed and a second move would add distance nobody asked for. Then it keeps the dead frame,
				# which is the safe failure, and the skip is counted so a case we have not thought of is visible.
				var _premove: float = moved_h
				# EPSILON, NOT A WALKING TICK. The extra move is a SECOND move in the same frame: the move_and_slide above
				# already ran under the walk velocity, because the climb block saw _climbing false. So the extra move is only correct when
				# that first move genuinely did nothing. Any nonzero pre-arm move is additive, however small, and the
				# band between epsilon and a walking tick is exactly where a body decelerating into a shallow step lives.
				if _premove < 0.0005:
					move_and_slide()
				else:
					_climb_arm_skips += 1
			_climb_touch = 0
			_climb_gap_min = 999.0
			# CANDIDATE count, not an arm count: this sits at the outer level of the block, so it fires on every tick the
			# candidate condition holds, armed or not. Arms are counted separately, at the point the climb arms.
			_climb_candidates += 1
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
# A step-up destination of STEP_NONE means "no place to stand from here".
const STEP_NONE := Vector3.INF
const STEP_CLEAR := 0.03
var _last_dest := Vector3.ZERO
var _last_dest_free := false
var _last_rise := 0.0
var _last_dir := Vector3.ZERO
var _last_depth := 0.0
var _dest_reason := ""

# The place to stand after one step-up, derived from the face the ankle probe meets. THE TREAD AND THE RISE ARE MEASURED,
# NEVER ASSUMED, AND THE FACE MAY BE TRIMESH (the H1 plinth riser is mesh collision, not a box, so a box-top shortcut
# returns nothing there). Three rays, no probe ladder:
#   1 ankle height, forward: the face being climbed, at distance face_d
#   2 straight down from above the cap a little past that face: the tread top, the first surface over the face
#   3 forward just above that tread: the next riser's face, which is the tread depth
# Then halfWidth = sqrt(r^2 - (r - rise)^2), the bottom sphere's half-width at the height of the NEXT riser's top, and
# advance = treadDepth - halfWidth, the furthest the centre can travel and still clear that riser. With r 0.2679 and a
# 0.195 rise on a 0.3000 tread: 0.3000 - 0.2580 = 0.0420 m. A different riser changes halfWidth and a different tread
# changes depth; neither may be hard-coded here.
func _derive_step(hprobe: Vector3, cap: float) -> Vector3:
	var dir := Vector3(hprobe.x, 0.0, hprobe.z)
	if dir.length() < 0.0001: return STEP_NONE
	dir = dir.normalized()
	# The body's own radius, read from its capsule: the face ray reaches one radius ahead and the advance below is
	# bounded by it. 0.2679 is only what 0.3 * K happens to be today.
	var rad: float = 0.2679
	if _cs != null and _cs.shape is CapsuleShape3D: rad = (_cs.shape as CapsuleShape3D).radius
	var space := get_world_3d().direct_space_state
	# THE FACE IS NOT ALWAYS AT THE ANKLE. One ray at 0.06 above the feet is blind to any face that starts higher than
	# that. East town's shop porch is a 0.2400 plate whose only vertical face runs from 0.1600 to 0.2400 with open air
	# beneath it, so the ankle ray passes under the lip and reports nohit while the body stands pressed against it.
	# THE SAMPLE HEIGHTS FOLLOW FROM THE CAP, they are not picked. Any set spaced no wider than the shortest face we
	# undertake to see is guaranteed to cross a face at least that tall, so the count is the interval 0.06..cap-0.02
	# divided by that height. STEP_FACE_MIN is 0.0800: the shop lip is exactly 0.0800 tall and it is the shortest
	# climbable face in the world today, so a face shorter than that may still be missed and is not claimed.
	# The nearest hit wins, so a riser the body is already against still beats the wall above it.
	var step_face_min := 0.0800
	var top_h: float = maxf(cap - 0.02, 0.06)
	var span_h: float = top_h - 0.06
	var nsamp: int = int(ceil(span_h / step_face_min)) + 1
	var hit: Dictionary = {}
	var hit_d := INF
	for si in nsamp:
		var hh_y: float = 0.06
		if nsamp > 1: hh_y = 0.06 + span_h * float(si) / float(nsamp - 1)
		var from := global_position + Vector3(0, hh_y, 0)
		# THE RAY HAS TO REACH PAST WHERE THE BODY ACTUALLY STOPS. The capsule stops a safe_margin (0.008) short of
		# touching the face, so a ray that reaches exactly the contact distance - rad + 0.06 - always falls 8 mm short
		# and reports nohit for ever: measured on a lone 0.35 m step, the body came to rest with its centre 0.3361 m
		# from the face while the ray reached 0.3279, and _dest_reason was "nohit" for 179 frames with zero lifts.
		# The 0.06 clearance is the ankle probe's offset, not slack for the margin, so the margin is added here.
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * (rad + 0.06 + safe_margin * 2.0))
		q.exclude = [get_rid()]
		var probe_hit := space.intersect_ray(q)
		if probe_hit.is_empty(): continue
		var d_hit: float = (Vector3(probe_hit.position.x, 0.0, probe_hit.position.z) - Vector3(global_position.x, 0.0, global_position.z)).dot(dir)
		if d_hit < hit_d: hit_d = d_hit; hit = probe_hit
	if hit.is_empty(): _dest_reason = "nohit"; return STEP_NONE
	var face_d: float = (Vector3(hit.position.x, 0.0, hit.position.z) - Vector3(global_position.x, 0.0, global_position.z)).dot(dir)
	if face_d < 0.0: face_d = 0.0
	# THE TREAD IS THE SHAPE THE RAY HIT, NOT THE BODY'S FIRST BOX. This used to read the first BoxShape3D child of the
	# collider, which is right only when a body holds one shape. The far field merges every east town house, its apron and
	# the sidewalk into one StaticBody3D of 56 shapes, so the first box is the sidewalk at y 0..0.35 and the derived tread
	# top came back 0.35 against feet at 0.3501: rise -0.0001, "flush", no lift, and a 0.15 m sill step could not be taken.
	# Measured 27 Dec at (304.4661, 0.350102, -12.80238) with the arm gate otherwise satisfied (level true, test_move true,
	# _is_step true, _lifts 0). The ray result carries the shape it hit, so the tread is read from that shape's own owner.
	var body = hit.collider
	var ch_shape: BoxShape3D = null
	var ch_top := NAN
	if body is CollisionObject3D and hit.has("shape"):
		var own = (body as CollisionObject3D).shape_find_owner(int(hit["shape"]))
		if own is CollisionShape3D and (own as CollisionShape3D).shape is BoxShape3D:
			ch_shape = (own as CollisionShape3D).shape as BoxShape3D
			ch_top = (own as Node3D).global_position.y + ch_shape.size.y * 0.5
	# NO GUESS FROM THE BODY. A shape that is not a box, or a face on a merged trimesh, used to fall back to the body's
	# first BoxShape3D - which on the far field's 56-shape body is the sidewalk. It now leaves the height unread and the
	# downward probe below finds the tread from the surface itself, which is what that probe is for. Measured on the sill:
	# the face the body presses against is shape 140 of a merged body, not the sill's own box, and the first-box guess
	# turned a 0.15 m step into "flush".
	if is_nan(ch_top):
		print("STEP_READ no box owner for shape %s; tread read by the downward probe" % str(hit.get("shape")))
	var tread_top := ch_top
	if is_nan(tread_top):
		var b0: Vector3 = global_position + dir * (face_d + 0.01) + Vector3(0, cap + 0.05, 0)
		var qb := PhysicsRayQueryParameters3D.create(b0, b0 + Vector3(0, -(cap + 0.30), 0))
		qb.exclude = [get_rid()]
		var hb := space.intersect_ray(qb)
		if hb.is_empty(): _dest_reason = "notread"; return STEP_NONE
		tread_top = (hb.position as Vector3).y
	var rise: float = tread_top - global_position.y
	_last_rise = rise
	if rise <= 0.0: _dest_reason = "flush"; return STEP_NONE
	# THE CAP IS A HEIGHT ABOVE THE FLOOR, NOT ABOVE THE BODY. cap means "a step up to this high above the floor the
	# player is standing on". Measuring it from the feet makes the cap move with the standing offset, which is an open
	# defect of its own (the body floats ~7 mm above a floor), so fixing that float would silently move the cap and no
	# check would say a word. Fall back to the feet only when there is no floor under the body.
	# THE PROBE MUST NOT REACH PAST THE LEDGE THE BODY IS STANDING ON. The first surface below a ledge is one riser
	# down, so a probe that falls past the edge reads the floor below the step and the step then measures as two
	# risers. Measured, not reasoned: a 0.60 m ray at the plinth read feet 0.6542, base 0.4550, tread 0.8450,
	# rise_body 0.1908, rise_floor 0.3900 against the 0.22 indoor cap and refused a legal 0.195 riser; a 0.20 m ray
	# still did it, because 0.20 is longer than the 0.195 riser it was falling past.
	# THE NUMBER, DERIVED. The shortest riser this route declares is 0.195 m (every stair and riser leg; the 0.02
	# door threshold is a threshold, not a rise). A reach below half of that, 0.0975 m, cannot land on the next
	# surface down whatever the ledge. 0.08 m is that bound with 18 mm to spare, and it clears the ~7.6 mm the body
	# floats above a floor by a factor of ten, so it still finds the surface under the feet. If the world ever
	# presents a riser shorter than 0.16 m this reach has to be revisited: that is the case that breaks it.
	# WHERE THE FLOOR IS, TAKEN FROM THE SOLVER FIRST. A ray does not detect the shape it starts inside, and on a 0.25
	# tread a 0.2679 capsule overlaps the riser it is climbing, so on the staircase the probe found nothing with the
	# tread 7 mm under the feet and fell back to the FEET: the cap was body-relative on exactly the surfaces this
	# change exists for (measured: 28 PROBEFALLBACK lines on the H1 flight). When the body is on the floor, the floor
	# contact the solver already resolved IS the surface under it, so read that first, the ray only when airborne, and
	# the feet only when neither answers.
	var base_y: float = global_position.y
	var _found_floor := false
	if is_on_floor():
		var fn: Vector3 = get_floor_normal()
		for _si in range(get_slide_collision_count()):
			var _c: KinematicCollision3D = get_slide_collision(_si)
			if _c.get_normal().dot(fn) > 0.99:
				base_y = _c.get_position().y
				_found_floor = true
				break
	var fq := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.05, 0), global_position + Vector3(0, -0.08, 0))
	fq.exclude = [get_rid()]
	var fh: Dictionary = {} if _found_floor else space.intersect_ray(fq)
	# A PROBE THAT FALLS BACK IS A ROW THAT MUST SAY SO. When the ray finds no surface the cap is measured from the
	# FEET, which is the body-relative measurement this change exists to remove, so a silent fallback would hide the
	# defect behind a passing check. The harness prints this on every etstep row and every climb arm.
	# THE LABEL MUST SAY WHERE THE NUMBER CAME FROM: solver contact, ray, or feet. A probe that answered from the
	# solver but printed "fell back" would be the same lie as a check that quietly does not run.
	_probe_src = "solver" if _found_floor else ("ray" if not fh.is_empty() else "feet")
	_probe_hit = _found_floor or not fh.is_empty()
	_probe_base = base_y
	if _probe_hit:
		pass
	else:
		print("PROBEFALLBACK feet %.4f at (%.3f,%.3f) tread_top %.4f: no solver floor contact and no surface within 0.08 m, cap measured from the FEET" % [global_position.y, global_position.x, global_position.z, tread_top])
	var rise_above_floor: float = tread_top - base_y
	if rise_above_floor > cap:
		_dest_reason = "above_cap %.4f>%.4f above floor" % [rise_above_floor, cap]
		print("CAPREFUSE feet %.4f base %.4f tread_top %.4f rise_body %.4f rise_floor %.4f cap %.4f hit %s z %.3f" % [global_position.y, base_y, tread_top, rise, rise_above_floor, cap, str(not fh.is_empty()), global_position.z])
		return STEP_NONE
	var depth := NAN
	var c0: Vector3 = global_position + dir * face_d + Vector3(0, rise + 0.02, 0)
	var qc := PhysicsRayQueryParameters3D.create(c0, c0 + dir * (cap * 3.0))
	qc.exclude = [get_rid()]
	var hc := space.intersect_ray(qc)
	if not hc.is_empty():
		depth = (Vector3(hc.position.x, 0.0, hc.position.z) - Vector3(c0.x, 0.0, c0.z)).dot(dir)
	if is_nan(depth) and ch_shape != null:
		depth = absf(ch_shape.size.x * dir.x) + absf(ch_shape.size.z * dir.z)
	if is_nan(depth):
		# No next riser within reach: the tread is wide enough for the whole capsule, so the radius is the constraint.
		depth = rad * 2.0
	if depth <= 0.0001: _dest_reason = "nodepth"; return STEP_NONE
	var d: float = rad - rise
	var half_w: float = sqrt(maxf(0.0, rad * rad - d * d))
	var adv: float = depth - half_w
	if adv < 0.0: adv = 0.0
	# A step-up advance is capped at the capsule radius: derived from the body rather than invented, it cannot touch a
	# tread whose uncapped advance already clamps to zero (0.250 tread), and on a deep landing it turns one half-metre
	# teleport into two steps, which is what a person does there anyway.
	if adv > rad: adv = rad
	_dest_reason = "adv %.4f (depth %.4f half %.4f rise %.4f)" % [adv, depth, half_w, rise]
	_last_dir = dir
	_last_depth = depth
	return global_position + dir * (face_d + adv) + Vector3(0, rise + STEP_CLEAR, 0)

# Is the capsule free at this destination? The shape is stated at its own origin (the capsule centre 0.85*K above the
# feet), never at the node's: a shape query at the node origin puts the capsule half a body underground.
# The clearance volume, not the whole capsule. A capsule standing anywhere on a 0.25 m tread overlaps the next riser: at
# the riser's top the bottom sphere's half-width is sqrt(r^2-(r-rise)^2) = 0.2579 against a 0.2679 radius, and the tread is
# only 0.25 deep, so a full-capsule query can never be free on this staircase and refused every stair leg. So the volume
# tested starts at the destination floor plus the step height plus STEP_CLEAR: below that line is the step being climbed,
# and the body's own slide resolves it; above that line everything must still be free, so a wall or a ceiling past a ledge
# is refused exactly as before. Same radius, same axis, only the bottom of the test capsule is raised to the cut.
func _dest_free(dest: Vector3, rise: float) -> bool:
	if _cs == null or _cs.shape == null: return false
	var cap := _cs.shape as CapsuleShape3D
	if cap == null: return false
	var cut: float = dest.y + rise + STEP_CLEAR
	var h: float = (dest.y + cap.height) - cut
	if h < cap.radius * 2.0: h = cap.radius * 2.0
	var q := CapsuleShape3D.new()
	q.radius = cap.radius
	q.height = h
	var ps := PhysicsShapeQueryParameters3D.new()
	ps.shape = q
	ps.transform = Transform3D(Basis(), Vector3(dest.x, cut + h * 0.5, dest.z))
	ps.exclude = [get_rid()]
	ps.margin = 0.002
	return get_world_3d().direct_space_state.intersect_shape(ps, 1).is_empty()

# Does the destination stand on floor? A ray straight down from just above it has to land within a few centimetres of the
# derived feet height and inside the player's own floor angle.
# The standing point can land exactly on the face plane of the tread it is climbing. A tread shallower than the capsule
# radius derives advance 0 by construction, so the destination sits on the edge and a straight-down ray there can miss the
# tread by millimetres. That refused a lift onto a surface that is perfectly standable: the 0.056 m exit ledge over every
# upper floor stopped the walker 0.271 m short of the face with the destination free and no floor found under it. So probe
# the destination first, then a little past it along the direction of travel, where the tread actually is. The walkability
# test is unchanged: same ray, same height tolerance, same floor angle, and the first probe still decides every case that
# worked before.
func _floor_at(dest: Vector3) -> bool:
	var offs: Array = [0.0, 0.02, 0.05]
	if _last_depth > 0.0: offs.append(minf(_last_depth * 0.5, 0.12))
	for o: float in offs:
		var p: Vector3 = dest + _last_dir * o + Vector3(0, 0.10, 0)
		var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -0.18, 0))
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty(): continue
		if absf((hit.position as Vector3).y - dest.y) > 0.06: continue
		if (hit.normal as Vector3).angle_to(Vector3.UP) <= floor_max_angle: return true
	return false

func _is_step(hprobe: Vector3) -> bool:
	var p := global_position + Vector3(0, 0.10, 0)
	var q := PhysicsRayQueryParameters3D.create(p, p + hprobe * 1.05)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): return true
	return (hit.normal as Vector3).angle_to(Vector3.UP) > floor_max_angle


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

# The surface under the feet this frame, by one short ray, and the drawn offset that removes any residual gap.
# Nothing here touches the capsule, the margin or the movement: it is a drawing offset on the body node only.
func _update_foot_offset(dt: float) -> void:
	var target := _foot_target
	var on := is_on_floor()
	if body != null and on:
		var space := get_world_3d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.02, 0.0), global_position - Vector3(0.0, 0.08, 0.0))
			q.exclude = [get_rid()]
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				var sy: float = (hit["position"] as Vector3).y
				# THE TARGET IS TAKEN AT A CONTACT, NOT EVERY FRAME. Re-reading it per frame let the gap flicker
				# across the threshold and the drawn feet moved 11 mm in a frame on flat ground, which is the
				# bobbing this correction must not create. So it is sampled when the body lands on a new surface,
				# and held until the next one.
				_foot_settle += dt
				var stale: bool = absf((global_position.y - sy) - _foot_target) > 0.002
				if not _was_on_floor or absf(sy - _foot_surface) > 0.001 or (_foot_settle > 0.25 and stale):
					var gap: float = global_position.y - sy
					target = minf(gap, minf(FOOT_GAP_MAX, safe_margin)) if gap > FOOT_GAP_MIN else 0.0
					_foot_surface = sy
					_foot_settle = 0.0
	if not on: _foot_settle = 0.0
	_was_on_floor = on
	if not on:
		target = 0.0
	_foot_target = target
	_foot_off = lerpf(_foot_off, target, clampf(dt / maxf(FOOT_GAP_SMOOTH, 0.001), 0.0, 1.0))
	if body != null:
		body.position = Vector3(0.0, -_foot_off, 0.0)

func _sync_body(dt: float) -> void:
	_update_foot_offset(dt)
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
