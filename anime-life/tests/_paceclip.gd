extends Node
# WALK vs RUN on a marked ground: real controller, same start, same fixed camera, two passes recorded frame by frame.
const PlayerScript := preload("res://player/player.gd")
const DIR := "/downloads/pace/"

class Stub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false

var pl: CharacterBody3D
var stub: Stub

func _ready() -> void:
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute(DIR)
	var w := Node3D.new(); add_child(w)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.62, 0.68, 0.76)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.0
	env.environment = e; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-1.0, 0.6, 0.0); w.add_child(sun)
	var g := StaticBody3D.new(); g.collision_layer = 1; g.collision_mask = 0
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(200, 1, 200); cs.shape = bs; cs.position = Vector3(0, -0.5, 0)
	g.add_child(cs); w.add_child(g)
	var gm := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 20)
	gm.mesh = pm; var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.44, 0.40); gm.material_override = mat; w.add_child(gm)
	for i in 13:
		var x: float = -6.0 + float(i)
		var post := MeshInstance3D.new(); var bx := BoxMesh.new()
		var tall: bool = i % 2 == 0
		bx.size = Vector3(0.10, 1.8 if tall else 0.9, 0.10)
		post.mesh = bx; post.position = Vector3(x, (1.8 if tall else 0.9) * 0.5, -0.9)
		var mm := StandardMaterial3D.new(); mm.albedo_color = Color(0.95, 0.95, 0.92) if tall else Color(0.75, 0.30, 0.25)
		post.material_override = mm; w.add_child(post)
	var cam := Camera3D.new(); cam.fov = 55.0; cam.near = 0.05; cam.far = 200.0
	w.add_child(cam); cam.current = true
	cam.position = Vector3(-0.6, 1.30, -3.40)
	cam.look_at(Vector3(0.4, 0.85, 0.0), Vector3.UP)
	pl = PlayerScript.new(); w.add_child(pl)
	pl.set_third_person(true)
	stub = Stub.new(); w.add_child(stub); pl.touch = stub
	for i in 10: await get_tree().process_frame
	for pass_i in 2:
		var tag := "walk" if pass_i == 0 else "run"
		var mag := 0.60 if pass_i == 0 else 1.00
		pl.yaw = 0.0
		pl.teleport(Vector3(-3.0, 0.10, 0.0))
		stub.move = Vector2.ZERO
		for i in 20: await get_tree().process_frame
		stub.move = Vector2(mag, 0)
		var n := 0
		for i in 120:
			await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png("%s%s_%03d.png" % [DIR, tag, n])
			n += 1
		var p: Vector3 = pl.global_position
		print("PACECLIP %s mag %.2f frames %d end x %.4f y %.4f travelled %.4f" % [tag, mag, n, p.x, p.y, p.x + 3.0])
	print("PACECLIP done")
	get_tree().quit(0)
