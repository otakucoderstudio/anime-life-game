extends Node3D
# Entry point. Builds the district from data/district.json, then the player.
const Builder := preload("res://world/district.gd")
const PlayerScript := preload("res://player/player.gd")
var player: CharacterBody3D
func _ready():
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.72, 0.84, 0.95)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.88, 0.95)
	e.ambient_light_energy = 0.45
	e.fog_enabled = true
	e.fog_light_color = Color(0.78, 0.86, 0.95)
	e.fog_density = 0.004
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 0.6
	sun.shadow_enabled = Quality.cfg().shadows
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	var d := Builder.new()
	d.name = "District"
	add_child(d)
	d.build()
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.global_position = Vector3(0, 0.1, 0)
	if OS.get_environment("AL_STATS") != "":
		get_tree().create_timer(1.0).timeout.connect(_stats)
func _stats():
	var rs := RenderingServer
	print("STATS draws=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
