extends Node3D
# A greybox interior (placeholder until a real interior model arrives). Built from a few
# boxes sharing materials. Exit through the door at the south wall.
const Street := preload("res://world/street.gd")
const Player := preload("res://player/player.gd")
const Controls := preload("res://core/touch_controls.gd")
const Game := preload("res://core/game.gd")
const W := 10.0   # x size
const D := 8.0    # z size
var player
var leaving := false
var fade: ColorRect
var mats := {}

func _mat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not mats.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; mats[k] = m
	return mats[k]

func _box(pos: Vector3, size: Vector3, col: Color, solid := true) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; bm.material = _mat(col); mi.mesh = bm; mi.position = pos; add_child(mi)
	if solid:
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = size; cs.shape = bx; sb.add_child(cs); sb.position = pos; add_child(sb)

func _ready() -> void:
	Game.place_leaving = true
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.1, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(1, 1, 0.97); env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-60, 20, 0); sun.light_energy = 0.4; add_child(sun)
	var pd: Dictionary = Game.PLACES[Game.place]
	if pd.has("greybox"): _konbini()
	else: _model_interior(pd)
	var c := Controls.new(); add_child(c)
	player = Player.new(); player.position = pd.start if pd.has("start") else Vector3(0, 0.15, D * 0.5 - 1.6); player.yaw = 0.0; player.cam_dist = 2.4; player.controls = c; add_child(player)
	player.set_view(false)
	c.view_toggled.connect(func(): player.set_view(not player.first_person))
	c.back_pressed.connect(func(): get_tree().change_scene_to_file("res://bench/bench.tscn"))
	var cl := CanvasLayer.new(); cl.layer = 80; add_child(cl)
	fade = ColorRect.new(); fade.color = Color(0, 0, 0, 0); fade.size = Vector2(1152, 648); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(fade)

func _konbini() -> void:
	var floor_c := Color(0.86, 0.86, 0.82); var wall_c := Color(0.95, 0.95, 0.9)
	_box(Vector3(0, -0.5, 0), Vector3(W, 1.0, D), floor_c)
	_box(Vector3(0, 3.1, 0), Vector3(W, 0.2, D), wall_c, false)
	_box(Vector3(0, 1.5, -D * 0.5), Vector3(W, 3.0, 0.2), wall_c)
	_box(Vector3(-W * 0.5, 1.5, 0), Vector3(0.2, 3.0, D), wall_c)
	_box(Vector3(W * 0.5, 1.5, 0), Vector3(0.2, 3.0, D), wall_c)
	# south wall with a 1.6 m door gap at x=0
	_box(Vector3(-W * 0.25 - 0.4, 1.5, D * 0.5), Vector3(W * 0.5 - 0.8, 3.0, 0.2), wall_c)
	_box(Vector3(W * 0.25 + 0.4, 1.5, D * 0.5), Vector3(W * 0.5 - 0.8, 3.0, 0.2), wall_c)
	_box(Vector3(0, 2.6, D * 0.5), Vector3(1.6, 0.8, 0.2), Color(0.5, 1.0, 0.7), false)
	# shelf aisles
	for i in 3:
		var z := -2.6 + i * 1.6
		_box(Vector3(-1.0, 0.8, z), Vector3(4.0, 1.6, 0.5), Color(0.75, 0.62, 0.45))
		for j in 4:
			_box(Vector3(-2.5 + j * 1.0, 1.15, z), Vector3(0.7, 0.4, 0.4), [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.9), Color(0.95, 0.8, 0.3), Color(0.4, 0.8, 0.5)][j], false)
	# drinks fridge along the east wall, counter at the north-west
	_box(Vector3(W * 0.5 - 0.5, 1.1, -0.6), Vector3(0.8, 2.2, 6.0), Color(0.6, 0.8, 0.95))
	_box(Vector3(-3.6, 0.55, -3.0), Vector3(2.8, 1.1, 0.9), Color(0.55, 0.4, 0.3))
	_box(Vector3(-3.6, 1.15, -3.0), Vector3(0.6, 0.12, 0.5), Color(0.2, 0.2, 0.25), false)

func _process(dt: float) -> void:
	if leaving:
		fade.color.a = minf(1.0, fade.color.a + dt * 3.0)
		if fade.color.a >= 1.0:
			var pl: Dictionary = Game.PLACES[Game.place]
			Game.street_spawn = pl.spawn; Game.street_yaw = pl.yaw
			get_tree().change_scene_to_file("res://scenes/walk.tscn")
		return
	var pdd: Dictionary = Game.PLACES[Game.place]
	var at_exit := false
	if pdd.has("exit") and player: at_exit = Vector2(player.position.x - pdd.exit.x, player.position.z - pdd.exit.z).length() < 0.6
	elif player: at_exit = player.position.z > D * 0.5 - 0.5 and absf(player.position.x) < 0.8
	if at_exit:
		leaving = true

# Real interior mesh: floor box, outer boundary with a door gap on the south side, and
# wall/furniture collision built from the mesh itself (vertical faces only).
func _model_interior(pd: Dictionary) -> void:
	var h := Street.model(pd.model)
	if h == null: return
	add_child(h)
	var bb := Street.aabb(h)
	var cx := bb.position.x + bb.size.x * 0.5; var cz := bb.position.z + bb.size.z * 0.5
	var fb := StaticBody3D.new(); var fcs := CollisionShape3D.new(); var fbx := BoxShape3D.new(); fbx.size = Vector3(bb.size.x + 0.4, 1.0, bb.size.z + 0.4); fcs.shape = fbx
	fb.add_child(fcs); fb.position = Vector3(cx, -0.5, cz); add_child(fb)
	var tris := PackedVector3Array()
	var ex: Vector3 = pd.exit
	for n in h.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var arrs := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX] if arrs[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := idx.size() if idx.size() > 0 else v.size()
		var xf: Transform3D = h.transform * mi.transform
		for i in range(0, count - 2, 3):
			var p: Array = []
			for k in 3: p.append(xf * v[idx[i + k] if idx.size() > 0 else i + k])
			var nrm: Vector3 = ((p[1] - p[0]).cross(p[2] - p[0])).normalized()
			var lo := minf(p[0].y, minf(p[1].y, p[2].y)); var hi := maxf(p[0].y, maxf(p[1].y, p[2].y))
			var c: Vector3 = (p[0] + p[1] + p[2]) / 3.0
			if Vector2(c.x - ex.x, c.z - ex.z).length() < 0.9 and hi < 2.3: continue  # the door: leave it open
			if absf(nrm.y) < 0.35 and hi > 0.25 and lo < 2.2:
				tris.append(p[0]); tris.append(p[1]); tris.append(p[2])
	print("interior wall tris ", tris.size() / 3)
	if tris.is_empty(): return
	var sh := ConcavePolygonShape3D.new(); sh.set_faces(tris); sh.backface_collision = true
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = sh; sb.add_child(cs); add_child(sb)
