extends CharacterBody3D
# Player: walks relative to the camera, third or first person.
# Movement runs in _process with the step split into <=1/30 s pieces, so a slow
# frame never freezes the character (the old game froze under 10 fps).
const SPEED := 3.2
const RUN_SPEED := 5.5
const GRAVITY := 20.0
const EYE := 1.55
const Street := preload("res://world/street.gd")
var controls: Node
var yaw := 0.0
var pitch := -0.15
var first_person := false
var cam: Camera3D
var model: Node3D
var anim: AnimationPlayer
var cam_dist := 3.6
var keys_move := Vector2.ZERO
var walk_t := 0.0
var limbs := {}

func _ready() -> void:
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.3; cap.height = 1.6
	cs.shape = cap; cs.position.y = 0.8; add_child(cs)
	model = Street.model("chars/girl_sakura.glb")
	if model:
		var b := Street.aabb(model); var s := 1.6 / maxf(b.size.y, 0.01)
		model.scale = Vector3.ONE * s; model.position.y = -b.position.y * s
		add_child(model)
		var sh := load("res://assets/shaders/char.gdshader") as Shader
		if sh:
			var mat := ShaderMaterial.new(); mat.shader = sh
			mat.set_shader_parameter("p_hair", Color(0.16, 0.1, 0.12)); mat.set_shader_parameter("p_top", Color(0.95, 0.95, 1.0))
			mat.set_shader_parameter("p_bot", Color(0.7, 0.2, 0.3)); mat.set_shader_parameter("p_acc", Color(0.9, 0.25, 0.35))
			for mi in model.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = mat
		anim = _find_anim(model)
		for n in ["legl", "legr", "arml", "armr"]:
			var l := model.find_child(n, true, false)
			if l: limbs[n] = l
	cam = Camera3D.new(); cam.far = 200; cam.current = true
	get_parent().add_child.call_deferred(cam)

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r: return r
	return null

func set_view(fp: bool) -> void:
	first_person = fp
	if model: model.visible = not fp
	cam.fov = 75.0 if fp else 62.0

func _process(dt: float) -> void:
	if controls:
		var l: Vector2 = controls.take_look()
		yaw -= l.x * 0.005
		pitch = clampf(pitch - l.y * 0.004, -1.2 if not first_person else -1.4, 1.2 if not first_person else 1.4)
	var mv: Vector2 = controls.move if controls else Vector2.ZERO
	var k := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if k != Vector2.ZERO: mv = k
	var dt_all := dt
	dt = minf(dt, 0.25)
	while dt > 0.0:
		var h := minf(dt, 1.0 / 30.0); dt -= h
		_step(h, mv)
	_animate(mv, dt_all)
	_camera()

func _animate(mv: Vector2, dt: float) -> void:
	var amt := mv.length()
	walk_t += dt * (6.0 + 4.0 * amt) * (1.0 if amt > 0.05 else 0.0)
	var sw := sin(walk_t) * 0.7 * minf(amt, 1.0)
	if limbs.has("legl"): limbs.legl.rotation.x = sw
	if limbs.has("legr"): limbs.legr.rotation.x = -sw
	if limbs.has("arml"): limbs.arml.rotation.x = -sw * 0.8
	if limbs.has("armr"): limbs.armr.rotation.x = sw * 0.8

func _step(h: float, mv: Vector2) -> void:
	var dir := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, yaw)
	var sp := RUN_SPEED if mv.length() > 0.9 else SPEED
	velocity.x = dir.x * sp; velocity.z = dir.z * sp
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * h
	move_and_slide()
	if dir.length() > 0.1 and model and not first_person:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), minf(1.0, h * 12.0))

func _camera() -> void:
	if not cam or not cam.is_inside_tree(): return
	var head := global_position + Vector3(0, EYE, 0)
	if first_person:
		cam.global_position = head
		cam.rotation = Vector3(pitch, yaw, 0)
	else:
		var back := Vector3(0, 0, 1).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
		var want := head + back * cam_dist + Vector3(0, 0.2, 0)
		var q := PhysicsRayQueryParameters3D.create(head, want, 1, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var pos := want if hit.is_empty() else (hit.position as Vector3).lerp(head, 0.08)
		cam.global_position = pos
		cam.look_at(head, Vector3.UP)
