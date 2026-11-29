extends Node3D
# Phase 1 scene: walk the street, third/first person, collision.
const Street := preload("res://world/street.gd")
const Player := preload("res://player/player.gd")
const Controls := preload("res://core/touch_controls.gd")
const Game := preload("res://core/game.gd")
var player

func _ready() -> void:
	var env := Environment.new(); env.background_mode = Environment.BG_SKY
	var sky := Sky.new(); var pm := PanoramaSkyMaterial.new()
	var p := "res://assets/sky/sky_2k_noon.jpg"
	if ResourceLoader.exists(p): pm.panorama = load(p)
	sky.sky_material = pm; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -30, 0); add_child(sun)
	Street.build(self, 10, true)
	var c := Controls.new(); add_child(c)
	player = Player.new(); player.position = Game.OUT_SPAWN if Game.from_home else Vector3(0, 0.2, -4)
	if Game.from_home: player.yaw = -PI * 0.5
	player.controls = c; add_child(player)
	player.set_view(false)
	c.view_toggled.connect(func(): player.set_view(not player.first_person))
	c.back_pressed.connect(func(): get_tree().change_scene_to_file("res://bench/bench.tscn"))

func _process(_d: float) -> void:
	if player and player.position.distance_to(Game.GATE) < 1.0 and not Game.from_home_leaving:
		Game.from_home_leaving = true
		get_tree().change_scene_to_file("res://scenes/home.tscn")
