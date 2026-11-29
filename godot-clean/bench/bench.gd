extends Node3D
# Phase 0 benchmark: a street built from the Hotaru kit with selectable load,
# shadows and render resolution, and a 10 s test that reports avg/worst frame time.
const A := "res://assets/"
const BLD := ["models/kbld/house_a.glb","models/kbld/house_b.glb","models/kbld/house_cottage.glb","models/kbld/house_duplex.glb","models/kbld/apartment_a.glb","models/kbld/apartment_b.glb","models/kbld/house_machiya.glb","models/kbld/house_terrace.glb"]
const PROPS := ["street/lamp_post_a.glb","street/vending_snack.glb","street/bollard.glb","trees/street_tree.glb","trees/sakura_a.glb","plants/hedge_run.glb"]
const CARS := ["models/props/car_hatch.glb","models/props/car_kei_van.glb","models/props/car_taxi.glb"]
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
	var img: Texture2D = load(A + "sky/sky_2k_noon.jpg") if ResourceLoader.exists(A + "sky/sky_2k_noon.jpg") else null
	pm.panorama = img; sky.sky_material = pm; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -30, 0); add_child(sun)
	cam = Camera3D.new(); cam.fov = 70; cam.far = 200; cam.position = Vector3(0, 1.6, 0); add_child(cam)
	add_child(street)
	_ui()
	_rebuild()

func _model(path: String) -> Node3D:
	if not cache.has(path):
		cache[path] = load(A + path) if ResourceLoader.exists(A + path) else null
	var ps: PackedScene = cache[path]
	return ps.instantiate() as Node3D if ps else null

func _aabb(n: Node, t := Transform3D.IDENTITY) -> AABB:
	var out := AABB(); var first := true
	if n is MeshInstance3D and n.mesh:
		out = t * n.mesh.get_aabb(); first = false
	for c in n.get_children():
		var ct := t
		if c is Node3D: ct = t * c.transform
		var b := _aabb(c, ct)
		if b.size != Vector3.ZERO:
			out = b if first else out.merge(b); first = false
	return out

func _place(path: String, pos: Vector3, rot: float, height: float, parent: Node3D) -> void:
	var m := _model(path)
	if m == null: return
	var b := _aabb(m)
	var s := height / maxf(b.size.y, 0.01)
	m.scale = Vector3.ONE * s
	m.position = pos - Vector3(0, b.position.y * s, 0)
	m.rotation.y = rot
	parent.add_child(m)

func _rebuild() -> void:
	for c in street.get_children(): c.queue_free()
	var rows: int = LOADS[load_i][1]
	length = rows * 12.0
	var ground := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(60, length + 80)
	ground.mesh = pl; ground.position = Vector3(0, 0, -length * 0.5)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.3, 0.3, 0.33); pl.material = gm
	street.add_child(ground)
	for i in rows:
		var z := -i * 12.0
		for side in [-1, 1]:
			var bi := (i * 2 + (0 if side < 0 else 1)) % BLD.size()
			_place(BLD[bi], Vector3(side * 12.0, 0, z), (PI * 0.5) if side < 0 else -PI * 0.5, 8.0 + float(bi % 3) * 3.0, street)
			_place(PROPS[(i + bi) % PROPS.size()], Vector3(side * 4.5, 0, z - 5.0), 0.0, 3.0 if (i + bi) % PROPS.size() < 3 else 6.0, street)
			if i % 2 == 0:
				_place(CARS[(i / 2 + (0 if side < 0 else 1)) % CARS.size()], Vector3(side * 3.0, 0, z - 2.0), 0.0, 1.5, street)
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
				["Test 10s", func(): Perf.start_record(10.0)]]:
		var b := Button.new(); b.text = spec[0]; b.custom_minimum_size = Vector2(150, 70)
		b.add_theme_font_size_override("font_size", 22); b.pressed.connect(spec[1]); box.add_child(b)
	info = Label.new(); info.position = Vector2(8, 520); info.add_theme_font_size_override("font_size", 18)
	info.add_theme_color_override("font_outline_color", Color.BLACK); info.add_theme_constant_override("outline_size", 6)
	cl.add_child(info)

func _process(dt: float) -> void:
	cam_z -= 6.0 * dt
	if cam_z < -length: cam_z = 0.0
	cam.position = Vector3(0, 1.6, cam_z)
