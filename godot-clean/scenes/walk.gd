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
	if Game.street_spawn != Vector3.INF:
		player.position = Game.street_spawn; player.yaw = Game.street_yaw; Game.street_spawn = Vector3.INF
	Game.place_leaving = false
	_signs()
	player.controls = c; add_child(player)
	player.set_view(false)
	c.view_toggled.connect(func(): player.set_view(not player.first_person))
	c.back_pressed.connect(func(): get_tree().change_scene_to_file("res://bench/bench.tscn"))

func _signs() -> void:
	for id in Game.PLACES:
		var pl: Array = Game.PLACES[id]
		if pl.size() > 3 and pl[3] == "door": continue
		var l := Label3D.new(); l.text = pl[2]; l.font_size = 64; l.pixel_size = 0.006; l.font = load("res://assets/fonts/Cairo-Bold.ttf"); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = pl[0] + Vector3(0.8, 3.2, 0); l.outline_size = 24; l.modulate = Color(0.6, 1.0, 0.75); add_child(l)
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.1, 3.0, 2.2); m.mesh = b; m.position = pl[0] + Vector3(1.4, 1.5, 0)
		var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.5, 1.0, 0.7); mt.emission_enabled = true; mt.emission = Color(0.2, 0.6, 0.35); b.material = mt; add_child(m)

func _process(_d: float) -> void:
	for id in Game.PLACES:
		var pl: Array = Game.PLACES[id]
		if player and not Game.place_leaving and player.position.distance_to(pl[0]) < 1.2:
			Game.place_leaving = true; Game.place = id
			get_tree().change_scene_to_file("res://scenes/place.tscn"); return
	if player and player.position.distance_to(Game.GATE) < 1.0 and not Game.from_home_leaving:
		Game.from_home_leaving = true
		get_tree().change_scene_to_file("res://scenes/home.tscn")
