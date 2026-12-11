extends Node3D
# The player's home (ground floor): one mesh, one draw call. Walk out through the front door.
const Street := preload("res://world/street.gd")
const Player := preload("res://player/player.gd")
const Controls := preload("res://core/touch_controls.gd")
const Game := preload("res://core/game.gd")
const DOOR := Vector3(-1.46, 0.0, -3.3)
const STAIRS := Vector3(-3.1, 0.0, -0.2)
const STAIRS_UP := Vector3(-3.1, 0.0, -1.05)
const UP_SHIFT := -2.82
var door_pivot: Node3D
var root_floor_is_ground := true
var player
var leaving := false
var stairs := false
var fade: ColorRect

func _ready() -> void:
	Game.from_home_leaving = false
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.1, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(1, 0.97, 0.92); env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-60, 20, 0); sun.light_energy = 0.35; add_child(sun)
	var upper := Game.home_floor == 1
	root_floor_is_ground = not upper
	var h := Street.model("models/interiors/home_upper_floor.glb" if upper else "models/interiors/home_ground_floor.glb")
	if upper and h: h.position.y = UP_SHIFT
	if h:
		add_child(h)
	if upper:
		# floor with a hole for the stairwell (NW), plus a rail on its south edge
		_box(Vector3(0.9, -0.5, 0), Vector3(6.6, 1.0, 7.4))
		_box(Vector3(-3.3, -0.5, 1.25), Vector3(1.8, 1.0, 4.9))
		_box(Vector3(-3.15, 0.8, -1.4), Vector3(1.6, 1.6, 0.2))
		for o in [[Vector3(0, 1.5, -3.6), Vector3(8.6, 3.0, 0.3)], [Vector3(0, 1.5, 3.6), Vector3(8.6, 3.0, 0.3)], [Vector3(-4.1, 1.5, 0), Vector3(0.3, 3.0, 7.4)], [Vector3(4.1, 1.5, 0), Vector3(0.3, 3.0, 7.4)]]:
			_box(o[0], o[1])
	else:
		_box(Vector3(0, -0.5, 0), Vector3(8.4, 1.0, 7.4))
	_wall_collision(h)
	if not upper:
		var d := Street.model("models/kbld/home_front_door.glb")
		if d:
			door_pivot = Node3D.new(); door_pivot.position = Vector3(-1.96, 0, -3.4); add_child(door_pivot); door_pivot.add_child(d)
	var c := Controls.new(); add_child(c)
	player = Player.new(); player.position = Game.home_spawn if Game.home_spawn != Vector3.INF else Vector3(-1.46, 0.15, -2.2); player.yaw = 0.0; player.cam_dist = 2.2; player.controls = c; add_child(player)
	player.set_view(false)
	c.view_toggled.connect(func(): player.set_view(not player.first_person))
	c.back_pressed.connect(func(): get_tree().change_scene_to_file("res://bench/bench.tscn"))
	var cl := CanvasLayer.new(); cl.layer = 80; add_child(cl)
	fade = ColorRect.new(); fade.color = Color(0, 0, 0, 0); fade.size = Vector2(1152, 648); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(fade)

# Collision from the walls and furniture of the interior mesh itself: only vertical faces
# between 0.2 m and 2.2 m high (no floor, no ceiling), so the shape stays small.
func _wall_collision(root: Node) -> void:
	if root == null: return
	var tris := PackedVector3Array()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var arrs := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX] if arrs[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := idx.size() if idx.size() > 0 else v.size()
		var xf: Transform3D = (root as Node3D).transform * mi.transform
		for i in range(0, count - 2, 3):
			var p: Array = []
			for k in 3: p.append(xf * v[idx[i + k] if idx.size() > 0 else i + k])
			var nrm: Vector3 = ((p[1] - p[0]).cross(p[2] - p[0])).normalized()
			var lo := minf(p[0].y, minf(p[1].y, p[2].y)); var hi := maxf(p[0].y, maxf(p[1].y, p[2].y))
			var ctr: Vector3 = (p[0] + p[1] + p[2]) / 3.0
			if root_floor_is_ground and ctr.x > -3.62 and ctr.x < -2.68 and ctr.z > -0.5 and ctr.z < 0.2 and hi < 2.15:
				continue  # the stair-room door leaf is baked into the mesh: leave it open to walk through
			if absf(nrm.y) < 0.35 and hi > 0.25 and lo < 2.2:
				tris.append(p[0]); tris.append(p[1]); tris.append(p[2])
	print("wall tris ", tris.size() / 3)
	if tris.is_empty(): return
	var sh := ConcavePolygonShape3D.new(); sh.set_faces(tris); sh.backface_collision = true
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = sh; sb.add_child(cs); add_child(sb)

func _box(pos: Vector3, size: Vector3, door_gap := false) -> void:
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = size; cs.shape = bx
	sb.add_child(cs); sb.position = pos; add_child(sb)

func _process(dt: float) -> void:
	if door_pivot and player:
		var near: bool = player.position.distance_to(DOOR) < 2.2
		door_pivot.rotation.y = lerpf(door_pivot.rotation.y, deg_to_rad(100.0) if near else 0.0, minf(1.0, dt * 6.0))
	if not leaving and player and Vector2(player.position.x, player.position.z).distance_to(Vector2((STAIRS_UP if Game.home_floor == 1 else STAIRS).x, (STAIRS_UP if Game.home_floor == 1 else STAIRS).z)) < (0.4 if Game.home_floor == 1 else 0.5):
		leaving = true; stairs = true
	if leaving:
		fade.color.a = minf(1.0, fade.color.a + dt * 3.0)
		if fade.color.a >= 1.0 and stairs:
			Game.home_floor = 1 - Game.home_floor
			Game.home_spawn = Vector3(-3.1, 0.15, -0.35) if Game.home_floor == 1 else Vector3(-3.1, 0.15, 0.6)
			get_tree().change_scene_to_file("res://scenes/home.tscn")
		elif fade.color.a >= 1.0:
			Game.home_floor = 0; Game.home_spawn = Vector3.INF
			Game.from_home = true
			get_tree().change_scene_to_file("res://scenes/walk.tscn")
		return
	if player and not stairs and not Game.home_floor == 1 and player.position.z < DOOR.z + 0.6 and absf(player.position.x - DOOR.x) < 0.7:
		leaving = true
