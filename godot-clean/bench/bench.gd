extends Node3D
# Phase 0 benchmark: a street built from the Hotaru kit with selectable load,
# shadows and render resolution, and a 10 s test that reports avg/worst frame time.
const Street := preload("res://world/street.gd")
const LOADS := [["Light", 4], ["Street", 10], ["Heavy", 24]]
const PIXELS := [["Full", 1.0], ["3/4", 0.75], ["1/2", 0.5]]
var load_i := 1
var pix_i := 0
var shadows := false
var cam: Camera3D
var sun: DirectionalLight3D
var street := Node3D.new()
var cam_z := 0.0
var length := 80.0
var info: Label
var cache := {}

func _ready() -> void:
	randomize()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new(); var pm := PanoramaSkyMaterial.new()
	var img: Texture2D = load("res://assets/sky/sky_2k_noon.jpg") if ResourceLoader.exists("res://assets/sky/sky_2k_noon.jpg") else null
	pm.panorama = img; sky.sky_material = pm; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -30, 0); add_child(sun)
	cam = Camera3D.new(); cam.fov = 70; cam.far = 200; cam.position = Vector3(0, 1.6, 0); add_child(cam)
	add_child(street)
	_ui()
	_rebuild()

func _rebuild() -> void:
	for c in street.get_children(): c.queue_free()
	length = Street.build(street, LOADS[load_i][1])
	_apply()

func _apply() -> void:
	sun.shadow_enabled = shadows
	sun.directional_shadow_max_distance = 40.0
	var s: float = PIXELS[pix_i][1]
	get_window().content_scale_size = Vector2i(int(1152 * s), int(648 * s))
	if info:
		info.text = "Load: %s (%d blocks)   Shadows: %s   Pixels: %s" % [LOADS[load_i][0], LOADS[load_i][1], "on" if shadows else "off", PIXELS[pix_i][0]]

func _ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	var box := HBoxContainer.new(); box.position = Vector2(8, 560); cl.add_child(box)
	for spec in [["Load", func(): load_i = (load_i + 1) % LOADS.size(); _rebuild()],
				["Shadows", func(): shadows = not shadows; _apply()],
				["Pixels", func(): pix_i = (pix_i + 1) % PIXELS.size(); _apply()],
				["Test 10s", func(): Perf.start_record(10.0)],
				["Walk", func(): get_tree().change_scene_to_file("res://scenes/walk.tscn")]]:
		var b := Button.new(); b.text = spec[0]; b.custom_minimum_size = Vector2(130, 70)
		b.add_theme_font_size_override("font_size", 22); b.pressed.connect(spec[1]); box.add_child(b)
	info = Label.new(); info.position = Vector2(8, 520); info.add_theme_font_size_override("font_size", 18)
	info.add_theme_color_override("font_outline_color", Color.BLACK); info.add_theme_constant_override("outline_size", 6)
	cl.add_child(info)

func _process(dt: float) -> void:
	cam_z -= 6.0 * dt
	if cam_z < -length: cam_z = 0.0
	cam.position = Vector3(0, 1.6, cam_z)
