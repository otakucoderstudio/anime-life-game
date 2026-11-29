extends Node3D
# Phase 1 scene: walk the street, third/first person, collision.
const Street := preload("res://world/street.gd")
const Player := preload("res://player/player.gd")
const Controls := preload("res://core/touch_controls.gd")
var player

func _ready() -> void:
	var env := Environment.new(); env.background_mode = Environment.BG_SKY
	var sky := Sky.new(); var pm := PanoramaSkyMaterial.new()
	var p := "res://assets/sky/sky_2k_noon.jpg"
	if ResourceLoader.exists(p): pm.panorama = load(p)
	sky.sky_material = pm; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -30, 0); add_child(sun)
	Street.build(self, 10)
	var c := Controls.new(); add_child(c)
	player = Player.new(); player.position = Vector3(0, 0.2, 4); player.controls = c; add_child(player)
	player.set_view(false)
	c.view_toggled.connect(func(): player.set_view(not player.first_person))
	c.back_pressed.connect(func(): get_tree().change_scene_to_file("res://bench/bench.tscn"))
