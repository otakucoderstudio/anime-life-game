extends Node3D
# East mall (Hotaru v12) at (146, 0, -69.5) yaw 0: the entrance frontage faces +Z onto avenue_1 at z -38.75.
# Detail model near, light model as the LOD. The GLB carries no collision, so the body is boxed here: three outer
# walls, the front wall with the canopy frontage left open as the way in, and the ground floor slab.
# Measured off the detail mesh: x 118.02..173.98, z -93.44..-45.53, y 0..16.24; the front glazing plane is z -49.2
# and the canopy frontage spans x 136..160. The floor slab top is 0.40 and the kerb in front is 0.35, so the entrance
# threshold is a 5 cm step.
const POS := Vector3(146.0, 0.0, -69.5)
const DIR := "res://assets/models/mall/"
const DETAIL := "mall_v12_detail"
const LIGHT := "mall_v12_light"
const LOD_R := 70.0            # detail inside this radius, the light model beyond it
const X0 := 118.02
const X1 := 173.98
const Z_FRONT := -49.2         # front glazing plane
const Z_BACK := -93.44
const OPEN0 := 136.0           # canopy frontage: the open way in
const OPEN1 := 160.0
const FLOOR_TOP := 0.40
const H := 16.24
const WALL := 0.6
var body: StaticBody3D
var detail: Node3D
var light: Node3D

func build() -> void:
	name = "Mall"; position = POS
	detail = _load(DETAIL); light = _load(LIGHT)
	for g in _geos(detail):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		g.visibility_range_end = LOD_R
	for g in _geos(light):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the LOD is only seen from far: no shadow pass
		g.visibility_range_begin = LOD_R
		g.visibility_range_end = 0.0
	body = StaticBody3D.new(); body.name = "MallBody"; add_child(body)
	# ground floor slab
	_box(Vector3((X0 + X1) * 0.5, FLOOR_TOP - 0.25, (Z_FRONT + Z_BACK) * 0.5),
		Vector3(X1 - X0, 0.5, Z_FRONT - Z_BACK))
	# front wall in two runs around the canopy frontage
	_box(Vector3((X0 + OPEN0) * 0.5, H * 0.5, Z_FRONT - WALL * 0.5), Vector3(OPEN0 - X0, H, WALL))
	_box(Vector3((OPEN1 + X1) * 0.5, H * 0.5, Z_FRONT - WALL * 0.5), Vector3(X1 - OPEN1, H, WALL))
	# back and side walls
	_box(Vector3((X0 + X1) * 0.5, H * 0.5, Z_BACK + WALL * 0.5), Vector3(X1 - X0, H, WALL))
	_box(Vector3(X0 + WALL * 0.5, H * 0.5, (Z_FRONT + Z_BACK) * 0.5), Vector3(WALL, H, Z_FRONT - Z_BACK))
	_box(Vector3(X1 - WALL * 0.5, H * 0.5, (Z_FRONT + Z_BACK) * 0.5), Vector3(WALL, H, Z_FRONT - Z_BACK))
	# the model carries no interior lighting: three shadowless omnis keep the atrium readable without a light per level
	for l in [Vector3(146.0, 7.5, -54.0), Vector3(146.0, 8.5, -66.0), Vector3(146.0, 8.5, -82.0)]:
		var o := OmniLight3D.new(); o.position = l - POS; o.omni_range = 26.0; o.light_energy = 1.3
		o.shadow_enabled = false; o.light_specular = 0.0
		add_child(o)

func _load(nm: String) -> Node3D:
	var ps = load(DIR + nm + ".glb")
	if ps == null: push_error("mall: missing " + nm); return null
	var n: Node3D = ps.instantiate(); n.name = nm; add_child(n); return n

func _geos(n: Node3D) -> Array:
	if n == null: return []
	return n.find_children("*", "GeometryInstance3D", true, false)

func _box(cw: Vector3, sz: Vector3) -> void:
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = sz; cs.shape = bx
	cs.position = cw - POS
	body.add_child(cs)
