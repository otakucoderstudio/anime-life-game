extends Node3D
# East mall (Hotaru v13) at (146, 0, -69.5) yaw 0: the entrance frontage faces +Z onto avenue_1 at z -38.75.
# Detail model near, light model as the LOD. The GLB carries no collision, so the body is boxed here: three outer
# walls, the front wall with the canopy frontage left open as the way in, and the ground floor slab.
# Measured off the detail mesh: x 118.02..173.98, z -93.44..-45.53, y 0..16.24; the front glazing plane is z -49.2
# and the canopy frontage spans x 136..160. The floor slab top is 0.40 and the kerb in front is 0.35, so the entrance
# threshold is a 5 cm step.
const POS := Vector3(146.0, 0.0, -69.5)
const DIR := "res://assets/models/mall/"
const DETAIL := "mall_v13_detail"
const LIGHT := "mall_v12_light"
const LOD_R := 70.0            # detail inside this radius, the light model beyond it
const X0 := 118.02
const X1 := 173.98
const Z_FRONT := -49.2         # front glazing plane
const Z_BACK := -93.44
const OPEN0 := 136.0           # canopy frontage: the open way in
const OPEN1 := 160.0
const GLASS_W := 141.25   # west edge of the door bay, measured off the detail mesh (her doors start at 141.30)
const GLASS_E := 150.75   # east edge of the door bay (her doors end at 150.70)
const FLOOR_TOP := 0.40
const H := 16.24
const WALL := 0.6
# Escalators (Hotaru v13 table, mall-local, origin at the footprint centre, +y up). Four runs, all toward +x,
# 2.08 m wide, 20 treads, riser 0.21, going 0.364, slope 29.98 deg. x 3.61..10.89 for every run.
const ESC_X0 := 3.61
const ESC_X1 := 10.89
const ESC_RUNS := [
	[3.285, 5.365, 0.51, 4.50],      # run_1: ground to level 1
	[5.685, 7.765, 0.51, 4.50],      # run_2: ground to level 1
	[-11.515, -9.435, 4.71, 8.70],   # run_3: level 1 to level 2
	[-9.115, -7.035, 4.71, 8.70],    # run_4: level 1 to level 2
]
const ESC_SPEED := 0.75             # m/s along the run, about a real escalator, slow enough for a phone joystick
var _esc_t := 0.0
var player: Node3D = null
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
	# The 24 m canopy frontage is mostly fixed glass; only her centre bay is the automatic door. Her GLB carries no
	# collision, so the fixed panes get their own full-height colliders and the door bay stays open. Bay frames measured
	# off the detail mesh: world 141.25 and 150.75 (her doors 141.30..150.70).
	_box(Vector3((OPEN0 + GLASS_W) * 0.5, H * 0.5, Z_FRONT - 0.12), Vector3(GLASS_W - OPEN0, H, 0.24))
	_box(Vector3((GLASS_E + OPEN1) * 0.5, H * 0.5, Z_FRONT - 0.12), Vector3(OPEN1 - GLASS_E, H, 0.24))
	# back and side walls
	_box(Vector3((X0 + X1) * 0.5, H * 0.5, Z_BACK + WALL * 0.5), Vector3(X1 - X0, H, WALL))
	_box(Vector3(X0 + WALL * 0.5, H * 0.5, (Z_FRONT + Z_BACK) * 0.5), Vector3(WALL, H, Z_FRONT - Z_BACK))
	_box(Vector3(X1 - WALL * 0.5, H * 0.5, (Z_FRONT + Z_BACK) * 0.5), Vector3(WALL, H, Z_FRONT - Z_BACK))
	_escalators()
	# the model carries no interior lighting: three shadowless omnis keep the atrium readable without a light per level
	for l in [Vector3(146.0, 7.5, -54.0), Vector3(146.0, 8.5, -66.0), Vector3(146.0, 8.5, -82.0)]:
		var o := OmniLight3D.new(); o.position = l - POS; o.omni_range = 26.0; o.light_energy = 1.3
		o.shadow_enabled = false; o.light_specular = 0.0
		add_child(o)

# Escalators: a ramp box per run so the player walks up the slope, landings at each level so they can step off and
# stand there, and a mover that carries whoever stands on a ramp along +x. The v13 mesh has no floor plates on the
# upper levels beyond these landings, so the upper galleries are reachable but not yet walkable.
func _escalators() -> void:
	for r in ESC_RUNS:
		var z0: float = float(r[0]); var z1: float = float(r[1])
		var y0: float = float(r[2]); var y1: float = float(r[3])
		var dx: float = ESC_X1 - ESC_X0
		var dy: float = y1 - y0
		var slope_len: float = sqrt(dx * dx + dy * dy)
		var ang: float = atan2(dy, dx)
		# the ramp surface: a thin box along the slope, top face on the tread line
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new(); b.size = Vector3(slope_len, 0.24, z1 - z0)
		cs.shape = b
		cs.position = Vector3((ESC_X0 + ESC_X1) * 0.5, (y0 + y1) * 0.5 - 0.12, (z0 + z1) * 0.5)
		cs.rotation.z = ang
		body.add_child(cs)
		# a low kerb each side of the run so the player cannot walk off the slope sideways
		for sz in [-1.0, 1.0]:
			var ks := CollisionShape3D.new()
			var kb := BoxShape3D.new(); kb.size = Vector3(slope_len, 0.55, 0.10)
			ks.shape = kb
			ks.position = Vector3((ESC_X0 + ESC_X1) * 0.5, (y0 + y1) * 0.5 + 0.25, (z0 + z1) * 0.5 + sz * ((z1 - z0) * 0.5 + 0.05))
			ks.rotation.z = ang
			body.add_child(ks)
	# Landings, top face at the level height. None of them covers a run's footprint: a slab over a run is a ceiling
	# above the ramp and stops the rider halfway up, which is exactly what the first attempt did.
	_landing(Vector2(10.89, 12.50), Vector2(3.28, 7.78), 4.502)     # level 1: arrival strip at the top of runs 1 and 2
	_landing(Vector2(2.00, 3.61), Vector2(3.28, 7.78), 4.502)       # level 1: strip at the foot of those runs
	_landing(Vector2(2.00, 12.50), Vector2(-11.52, 3.28), 4.502)    # level 1: the rest of that floor, clear of the wells
	_landing(Vector2(10.89, 12.50), Vector2(-11.52, -7.03), 8.702)  # level 2: arrival strip at the top of runs 3 and 4

func _landing(xr: Vector2, zr: Vector2, top: float) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new(); b.size = Vector3(xr.y - xr.x, 0.30, zr.y - zr.x)
	cs.shape = b
	cs.position = Vector3((xr.x + xr.y) * 0.5, top - 0.15, (zr.x + zr.y) * 0.5)
	body.add_child(cs)

# height of a run's tread line at a mall-local x, or -1 when x is outside that run
func _esc_y(r: Array, x: float) -> float:
	if x < ESC_X0 - 0.05 or x > ESC_X1 + 0.05: return -1.0
	var t: float = clampf((x - ESC_X0) / (ESC_X1 - ESC_X0), 0.0, 1.0)
	return lerpf(float(r[2]), float(r[3]), t)

func _physics_process(dt: float) -> void:
	if player == null: return
	var lp: Vector3 = player.global_position - POS
	for r in ESC_RUNS:
		if lp.z < float(r[0]) - 0.1 or lp.z > float(r[1]) + 0.1: continue
		var y: float = _esc_y(r, lp.x)
		if y < 0.0: continue
		# standing on the run: within a step of its tread line. Carry the body along the slope itself, so the ramp
		# collider keeps it on the treads instead of the mover fighting gravity.
		if lp.y > y - 0.9 and lp.y < y + 0.7:
			var slope: float = (float(r[3]) - float(r[2])) / (ESC_X1 - ESC_X0)
			player.global_position += Vector3(ESC_SPEED * dt, slope * ESC_SPEED * dt, 0.0)
			return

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
