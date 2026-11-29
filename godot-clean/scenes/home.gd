extends Node3D
# The player's home (ground floor): one mesh, one draw call. Walk out through the front door.
const Street := preload("res://world/street.gd")
const Player := preload("res://player/player.gd")
const Controls := preload("res://core/touch_controls.gd")
const Game := preload("res://core/game.gd")
const DOOR := Vector3(-1.46, 0.0, -3.3)
var player
var leaving := false
var fade: ColorRect

func _ready() -> void:
	Game.from_home_leaving = false
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.1, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(1, 0.97, 0.92); env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-60, 20, 0); sun.light_energy = 0.35; add_child(sun)
	var h := Street.model("models/interiors/home_ground_floor.glb")
	if h:
		add_child(h)
	# Simple collision for now: floor plus the four outer walls (inner walls are visual only, see README).
	_box(Vector3(0, -0.5, 0), Vector3(8.4, 1.0, 7.4))
	_box(Vector3(0, 1.5, -3.55), Vector3(8.4, 3.0, 0.3), true)
	_box(Vector3(0, 1.5, 3.55), Vector3(8.4, 3.0, 0.3))
	_box(Vector3(-4.05, 1.5, 0), Vector3(0.3, 3.0, 7.4))
	_box(Vector3(4.05, 1.5, 0), Vector3(0.3, 3.0, 7.4))
	var c := Controls.new(); add_child(c)
	player = Player.new(); player.position = Vector3(-1.46, 0.15, -2.2); player.yaw = 0.0; player.cam_dist = 2.2; player.controls = c; add_child(player)
	player.set_view(false)
	c.view_toggled.connect(func(): player.set_view(not player.first_person))
	c.back_pressed.connect(func(): get_tree().change_scene_to_file("res://bench/bench.tscn"))
	var cl := CanvasLayer.new(); cl.layer = 80; add_child(cl)
	fade = ColorRect.new(); fade.color = Color(0, 0, 0, 0); fade.size = Vector2(1152, 648); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(fade)

func _box(pos: Vector3, size: Vector3, door_gap := false) -> void:
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = size; cs.shape = bx
	sb.add_child(cs); sb.position = pos; add_child(sb)

func _process(dt: float) -> void:
	if leaving:
		fade.color.a = minf(1.0, fade.color.a + dt * 3.0)
		if fade.color.a >= 1.0:
			Game.from_home = true
			get_tree().change_scene_to_file("res://scenes/walk.tscn")
		return
	if player and player.position.z < DOOR.z + 0.6 and absf(player.position.x - DOOR.x) < 0.7:
		leaving = true
