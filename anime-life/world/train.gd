extends Node3D
# Rail B2 service. One two-car set shuttles the south leg: S2 hall -> south ramp -> Av5 level crossing -> dip tunnel.
# The rail kit has no train model, so the cars are built here from primitives as a stand-in until a proper model exists.
# Geometry: x 0 (data/rail_south.json), rail head y -5.55 underground and -0.05 at street level, crossing centred z 100.
const X := 0.0
const SPEED := 8.0
const DWELL := 5.0
const CAR_L := 18.0
const CAR_GAP := 0.5
const STOP_Z := 29.0            # S2 platform centre
const PATH := [[12.0, -5.55], [47.0, -5.55], [72.0, -0.05], [113.9, -0.05], [138.9, -5.55], [150.5, -5.55]]   # [z, y]
const GATE_Z := [88.0, 112.0]   # the gates are down while any part of the set is inside this stretch
const RAIL_HEAD := 0.50         # rail head above the track piece origin: Hotaru's cars have their origin at rail top
const DIR_M := "res://assets/models/train/"
const CARS := ["train_lead_20_v5", "train_mid_20_v5"]   # lead + mid: 2 x 20 m fits the 36.5 m platform halls

var cfg := {}         # optional override: {"x":, "path": [[z, y], ...], "stop":, "gate_z": [lo, hi]}
var z := 150.5        # leading end of the set
var dir := -1.0       # -1 runs north (toward the hall), +1 runs south
var dwell := 0.0
var crossing: Node = null
var _cars: Array = []
var _armed := true    # false after stopping at the platform until the set clears it
var _path: Array = PATH
var _x := X
var _stop := STOP_Z
var _gate: Array = GATE_Z

func build() -> void:
	crossing = get_parent().get("crossing")
	if cfg.has("path"): _path = cfg.path
	if cfg.has("x"): _x = float(cfg.x)
	if cfg.has("stop"): _stop = float(cfg.stop)
	if cfg.has("gate_z"): _gate = cfg.gate_z
	z = _path[_path.size() - 1][0]; dir = -1.0
	_make_car(0, Color(0.87, 0.88, 0.89), true)
	_make_car(1, Color(0.87, 0.88, 0.89), false)
	_place()

func _make_car(i: int, body_col: Color, cab: bool) -> void:
	var car := Node3D.new(); car.name = "Car%d" % i; add_child(car); _cars.append(car)
	if i < CARS.size() and ResourceLoader.exists(DIR_M + CARS[i] + ".glb"):
		var inst: Node3D = (load(DIR_M + CARS[i] + ".glb") as PackedScene).instantiate()
		for g in inst.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		car.add_child(inst)
		return   # Hotaru's model replaces the primitive body below
	var body_mat := StandardMaterial3D.new(); body_mat.albedo_color = body_col; body_mat.roughness = 0.45
	var win_mat := StandardMaterial3D.new(); win_mat.albedo_color = Color(0.10, 0.14, 0.19); win_mat.roughness = 0.15; win_mat.metallic = 0.3
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.16, 0.17, 0.18); dark.roughness = 0.9
	var stripe := StandardMaterial3D.new(); stripe.albedo_color = Color(0.10, 0.50, 0.33); stripe.roughness = 0.5
	var lamp := StandardMaterial3D.new(); lamp.albedo_color = Color(1.0, 0.96, 0.85); lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.95, 0.8); lamp.emission_energy_multiplier = 3.0
	_add(car, Vector3(0, 1.80, 0), Vector3(2.70, 2.60, CAR_L), body_mat)          # body shell
	_add(car, Vector3(0, 2.35, 0), Vector3(2.72, 0.85, CAR_L - 2.6), win_mat)     # window band
	_add(car, Vector3(0, 1.05, 0), Vector3(2.74, 0.22, CAR_L - 0.6), stripe)      # line colour stripe
	_add(car, Vector3(0, 3.20, 0), Vector3(2.30, 0.22, CAR_L - 1.0), dark)        # roof
	_add(car, Vector3(0, 0.42, 0), Vector3(2.20, 0.55, CAR_L - 3.0), dark)        # underframe
	if cab:
		_add(car, Vector3(0, 2.10, -CAR_L / 2.0 - 0.15), Vector3(2.40, 1.60, 0.30), dark)     # cab face at the leading end (-Z)
		for sx in [-0.85, 0.85]:
			_add(car, Vector3(sx, 1.35, -CAR_L / 2.0 - 0.32), Vector3(0.42, 0.26, 0.10), lamp)   # headlights

func _add(car: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	mi.material_override = mat; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(mi)

func _y_at(pz: float) -> float:
	for i in range(_path.size() - 1):
		var a: Array = _path[i]; var b: Array = _path[i + 1]
		if pz >= a[0] and pz <= b[0]:
			var t: float = (pz - a[0]) / (b[0] - a[0])
			return lerpf(a[1], b[1], t)
	return _path[_path.size() - 1][1]

func _place() -> void:
	var y := _y_at(z)
	rotation.y = 0.0 if dir < 0.0 else PI
	for i in _cars.size():
		var c := _cars[i] as Node3D
		var cz: float = z - dir * (CAR_L / 2.0 + float(i) * (CAR_L + CAR_GAP))
		c.position = Vector3(0.0, _y_at(cz) - y + RAIL_HEAD, cz - z)   # keep the node at the leading end so y differences stay local
		c.rotation.y = 0.0
	position = Vector3(_x, y, z)
	_update_gates()

func _update_gates() -> void:
	if crossing == null or _gate.is_empty(): return
	var rear: float = z - dir * (2.0 * CAR_L + CAR_GAP)
	var lo: float = minf(z, rear); var hi: float = maxf(z, rear)
	crossing.set_crossing_closed(lo < _gate[1] and hi > _gate[0])

# one tick of the service; public so tests can drive it without waiting in real time
func step(dt: float) -> void:
	if dwell > 0.0:
		dwell -= dt
		if dwell <= 0.0: _armed = true
		_place()
		return
	var nz: float = z + dir * SPEED * dt
	# platform stop: hold at S2 while the set is heading north, and again on the way back south
	if _armed and ((dir < 0.0 and z > _stop and nz <= _stop) or (dir > 0.0 and z < _stop and nz >= _stop)):
		z = _stop; dwell = DWELL; _armed = false
		_place()
		return
	z = nz
	if dir < 0.0 and z <= _path[0][0]:
		z = _path[0][0]; dir = 1.0
	elif dir > 0.0 and z >= _path[_path.size() - 1][0]:
		z = _path[_path.size() - 1][0]; dir = -1.0
	_place()

func _process(dt: float) -> void:
	step(dt)

# state for tests and reports
func state() -> Dictionary:
	return {"z": z, "y": position.y, "dir": dir, "dwell": dwell, "gates": crossing != null and crossing.get("_x_closed")}
