extends Node3D
# Drag another player around the screen (Marwan, 7:24): no permission, no request. Press on a player and a ring shows
# on his face; drag and his body follows your finger across the ground; let go and he stays where you dropped him.
var player: Node3D = null
var net: Node = null
var touch: Node = null
var cam: Camera3D = null
var pick_px := 150.0          # how near the finger has to be to a player, in screen pixels
var _id := 0                  # the player being dragged
var _idx := -1                # the touch index that owns the drag
var _ring: MeshInstance3D = null
var _send_t := 0.0

func _ready() -> void:
	_ring = _make_ring()
	add_child(_ring)
	_ring.visible = false

# a flat ring, unshaded and drawn over everything, so it reads as a mark on the player's face
func _make_ring() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	var ri := 0.15
	var ro := 0.21
	for i in n:
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		var p0 := Vector3(cos(a0) * ri, sin(a0) * ri, 0.0)
		var p1 := Vector3(cos(a1) * ri, sin(a1) * ri, 0.0)
		var p2 := Vector3(cos(a1) * ro, sin(a1) * ro, 0.0)
		var p3 := Vector3(cos(a0) * ro, sin(a0) * ro, 0.0)
		for v in [p0, p1, p2, p0, p2, p3]: st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.32, 0.24, 0.95)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _camera() -> Camera3D:
	if cam == null and player != null: cam = player.get("cam")
	return cam

func _ui_blocked(pos: Vector2) -> bool:
	if touch == null: return false
	var ph = touch.get("phone_host")
	if ph != null and ph.visible and ph.has_method("kind_at") and ph.kind_at(pos) != "": return true
	if touch.has_method("ui_hit"): return touch.ui_hit(pos)
	return false

# the player under a screen point, or 0
func _pick(pos: Vector2) -> int:
	var c := _camera()
	if c == null or net == null: return 0
	var best := 0
	var bd := pick_px
	for id in net.avatars.keys():
		var a = net.avatars[id]
		if a == null or not is_instance_valid(a): continue
		var head: Vector3 = (a as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
		if c.is_position_behind(head): continue
		var d: float = c.unproject_position(head).distance_to(pos)
		if d < bd: bd = d; best = int(id)
	return best

# the ground point under a screen point, on the plane the dragged player is standing on
func _ground(pos: Vector2, y: float) -> Vector3:
	var c := _camera()
	if c == null: return Vector3.ZERO
	var o: Vector3 = c.project_ray_origin(pos)
	var d: Vector3 = c.project_ray_normal(pos)
	if absf(d.y) < 0.0001: return Vector3.ZERO
	var t: float = (y - o.y) / d.y
	if t < 0.0: return Vector3.ZERO
	return o + d * t

func _input(e: InputEvent) -> void:
	if net == null or player == null or not bool(net.get("on")): return
	if e is InputEventScreenDrag:
		if _id != 0 and e.index == _idx:
			_drag_to(e.position)
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion:
		if _id != 0 and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_drag_to(e.position)
			get_viewport().set_input_as_handled()
		return
	var pos := Vector2.ZERO
	var idx := -1
	var press := false
	if e is InputEventScreenTouch:
		pos = e.position; idx = e.index; press = e.pressed
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		pos = e.position; idx = 0; press = e.pressed
	else:
		return
	if press:
		if _id != 0: return
		if _ui_blocked(pos): return
		var who := _pick(pos)
		if who == 0: return
		_id = who; _idx = idx
		net.grab(who)
		_show_ring()
		get_viewport().set_input_as_handled()
	elif _id != 0 and idx == _idx:
		_end()
		get_viewport().set_input_as_handled()

func _show_ring() -> void:
	var a = net.avatars.get(_id) if net.avatars.has(_id) else null
	if a == null or not is_instance_valid(a):
		_ring.visible = false
		return
	_ring.global_position = (a as Node3D).global_position + Vector3(0.0, 1.62, 0.0)
	_ring.visible = true

func _drag_to(pos: Vector2) -> void:
	var a = net.avatars.get(_id) if net.avatars.has(_id) else null
	if a == null or not is_instance_valid(a): return
	var an := a as Node3D
	var g := _ground(pos, an.global_position.y)
	if g == Vector3.ZERO: return
	an.global_position = Vector3(g.x, an.global_position.y, g.z)
	_show_ring()
	_send_t += 1.0 / 60.0
	if _send_t >= 0.05:
		_send_t = 0.0
		net.drag_held(Vector3(g.x, an.global_position.y, g.z))

func _end() -> void:
	_id = 0
	_idx = -1
	_ring.visible = false
	if net != null: net.release()
