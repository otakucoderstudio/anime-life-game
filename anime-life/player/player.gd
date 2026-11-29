extends CharacterBody3D
# Walking player. Third person camera that follows behind. Keyboard (WASD/arrows) on desktop.
# Touch joystick comes with the UI step.
const SPEED := 5.0
var cam: Camera3D
var yaw := 0.0
var cam_fp := false
var indoor := false
var touch: Node = null
var pitch := 0.0
var body: Node3D = null
var skip_frames := 0   # after a teleport the physics server still holds the old transform; skip move_and_slide for 2 steps
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_V: cam_fp = not cam_fp
func _ready():
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.3; cap.height = 1.7
	cs.shape = cap; cs.position.y = 0.85; add_child(cs)
	platform_floor_layers = 0; platform_wall_layers = 0  # no moving platforms in this world; stops a stale-platform offset after teleports
	body = load("res://actors/character.gd").new()
	add_child(body)
	if not body.setup():
		body.queue_free(); body = null
		var vis := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = 0.35; cm.height = 1.7
		vis.mesh = cm; vis.position.y = 0.85; add_child(vis)
	cam = Camera3D.new(); cam.fov = 55; cam.near = 0.3; cam.far = 600.0; cam.top_level = true; add_child(cam)
	cam.current = true
func teleport(p: Vector3) -> void:
	global_position = p; velocity = Vector3.ZERO; skip_frames = 2
func _physics_process(dt: float) -> void:
	if skip_frames > 0:
		skip_frames -= 1; return
	var v := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if touch != null:
		if touch.move.length() > 0.1: v = touch.move
		var lk: Vector2 = touch.take_look()
		yaw -= lk.x * 0.006
		pitch = clampf(pitch - lk.y * 0.004, -0.6, 0.6)
	var dir := Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)
	velocity.x = dir.x * SPEED; velocity.z = dir.z * SPEED
	velocity.y = -2.0 if is_on_floor() else velocity.y - 20.0 * dt
	# simple step-up so the player can climb the 0.35 m sidewalk
	var hmove := Vector3(velocity.x, 0, velocity.z) * dt
	if is_on_floor() and hmove.length() > 0.001 and test_move(global_transform, hmove) and not test_move(global_transform.translated(Vector3(0, 0.45, 0)), hmove):
		global_position.y += 0.4
	move_and_slide()
	if body != null:
		body.visible = not cam_fp
		if dir.length() > 0.1: body.rotation.y = lerp_angle(body.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 12.0))
		body.animate(Vector2(velocity.x, velocity.z).length(), dt)
	if cam_fp:
		cam.global_position = global_position + Vector3(0, 1.6, 0)
		cam.global_rotation = Vector3(pitch, yaw, 0)
	else:
		var back := (Vector3(0, 4.6, 3.6) if indoor else Vector3(0, 3.2, 6.0)).rotated(Vector3.UP, yaw)
		cam.global_position = global_position + back
		cam.look_at(global_position + Vector3(0, 1.2, 0))
