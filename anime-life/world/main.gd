extends Node3D
# Entry point. Builds the district from data/district.json, then the player.
const Builder := preload("res://world/district.gd")
const PlayerScript := preload("res://player/player.gd")
var player: CharacterBody3D
var district: Node3D
var env: Environment
var sun: DirectionalLight3D
var interior: Node3D
var inside_kind := ""
var return_pos := Vector3.ZERO
var interior_specs := {}
var colliders := {}
var street_lights_on := true
const InteriorScript := preload("res://world/interior.gd")
func _ready():
	var wenv := WorldEnvironment.new()
	var e := Environment.new()
	env = e
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.72, 0.84, 0.95)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.88, 0.95)
	e.ambient_light_energy = 0.45
	e.fog_enabled = true
	e.fog_light_color = Color(0.78, 0.86, 0.95)
	e.fog_density = 0.004
	wenv.environment = e
	add_child(wenv)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 0.6
	sun.shadow_enabled = Quality.cfg().shadows
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	var d := Builder.new()
	d.name = "District"
	district = d
	add_child(d)
	d.build()
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v3.json"))
	for it in map.interiors: interior_specs[it.kind] = it
	colliders = JSON.parse_string(FileAccess.get_file_as_string("res://docs/hotaru/colliders-v1/colliders.json"))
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

func _physics_process(_dt: float) -> void:
	if player == null: return
	if inside_kind == "":
		for dr in district.data.doors:
			var p := Vector3(dr.p[0], 0, dr.p[2])
			if dr.kind in InteriorScript.FILES and player.global_position.distance_to(p) < 1.0:
				var ret := Vector3(dr.side * 6.2, 0.1, dr.p[2])
				if dr.has("ret"): ret = Vector3(dr.ret[0], 0.1, dr.ret[2])
				enter(dr.kind, ret)
				break
	else:
		var sp: Dictionary = interior_specs[inside_kind]
		var lp: Vector3 = player.global_position - interior.global_position
		if lp.z < -float(sp.hz) + 0.5 and absf(lp.x - float(sp.door_x)) < 1.2:
			exit_interior()

func enter(kind: String, ret: Vector3) -> void:
	var idx: int = InteriorScript.FILES.keys().find(kind)
	var it: Node3D = InteriorScript.new()
	it.position = Vector3(300.0 + idx * 40.0, 0, 0)
	add_child(it)
	if not it.build(kind, interior_specs[kind], colliders):
		it.queue_free(); return
	interior = it; inside_kind = kind; return_pos = ret
	district.visible = false
	sun.light_energy = 0.5
	env.ambient_light_energy = 0.8
	env.fog_enabled = false
	player.indoor = true
	player.global_position = it.spawn_point()
	player.yaw = PI

func exit_interior() -> void:
	player.global_position = return_pos
	player.yaw = 0.0
	player.indoor = false
	district.visible = true
	sun.light_energy = 0.6
	env.ambient_light_energy = 0.45
	env.fog_enabled = true
	interior.queue_free(); interior = null; inside_kind = ""
