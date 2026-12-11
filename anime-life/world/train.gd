extends Node3D
# Rail B2 service. One two-car set shuttles the south leg: S2 hall -> south ramp -> Av5 level crossing -> dip tunnel.
# The rail kit has no train model, so the cars are built here from primitives as a stand-in until a proper model exists.
# Geometry: x 0 (data/rail_south.json), rail head y -5.55 underground and -0.05 at street level, crossing centred z 100.
const X := 0.0
const SPEED := 8.0
const DWELL := 90.0            # Marwan: a 1.5 minute stand at each station, counted down on the board
const CAR_L := 16.0            # Hotaru v7 body length; the set is built from this and the gap, so a shorter car re-lengths the whole consist
const CAR_GAP := 0.4            # v7 pitch 16.4 m: a 16.0 m body and a 0.4 m gap
const GANG_W := 1.10          # gangway doorway width in each end wall, and the floor plate across the coupling
# A gangway bellows across every coupling, the way a real one is built: a short tube with its own floor, walls and
# roof, reaching past both end walls so the seam between two cars stays inside it whatever the curve does. Without
# it the doorway is a hole in a wall you look at edge-on, which reads as "still no door".
const BELLOW_W := 1.30       # inner width: a little wider than the 1.10 m doorway, so the tube frames the opening
const BELLOW_H := 1.84       # floor to roof, just under the car roof so it does not stick out from outside
const BELLOW_OVER := 0.42    # how far it reaches into each car, past that car's end wall
const BELLOW_INK := Color(0.17, 0.18, 0.21)   # the bellows' own colour: dark, but not a void
const STOP_Z := 29.0            # S2 platform centre
const PATH := [[12.0, -5.55], [47.0, -5.55], [72.0, -0.05], [113.9, -0.05], [138.9, -5.55], [150.5, -5.55]]   # [z, y]
const GATE_Z := [88.0, 112.0]   # the gates are down while any part of the set is inside this stretch
# The south line does not stop at a wall: past the dip it follows the left curve and runs on into the east tunnel.
# Curve numbers are data/rail_south.json curve.track: a 14 m radius quarter turn from (x 0, z 150.9) to (14, 164.9).
const CURVE_Z := 150.9
const CURVE_R := 14.0
const CURVE_EXT := 40.0         # metres of east tunnel the set runs into after the curve, so it turns round out of sight
const RAIL_HEAD := 0.50         # rail head above the track piece origin: Hotaru's cars have their origin at rail top
const DIR_M := "res://assets/models/train/"
# Consist. Hotaru v7: four 16 m cars at a 16.4 m pitch, 65.2 m overall against a 36 m platform deck.
# The set stops flush to the deck's south edge, so the overhang goes north into the cover tunnel at S1 and
# into the jog bore at S2, and only the cars standing at the deck open their doors.
const CONSIST := ["train_lead_16_v8", "train_sleep_16_v8", "train_games_16_v8", "train_dance_16_v8"]
const CONSIST_20 := CONSIST      # older name kept so nothing else has to change

var cfg := {}         # optional override: {"x":, "path": [[z, y], ...], "stop":, "gate_z": [lo, hi]}
var z := 150.5        # leading end of the set
var dir := -1.0       # -1 runs north (toward the hall), +1 runs south
var dwell := 0.0
var crossing: Node = null
var _cars: Array = []
var _bridges: Array = []      # floor plates across the couplings, one per gap, moved with both cars every frame
var _bellows: Array = []
var _bridge_shapes: Array = []   # the plate collider and mesh, kept so the plate can stretch to the live gap on a curve
var _bridge_meshes: Array = []      # the tube over each of those plates: floor, walls and roof hiding the seam
var cars: Array = CONSIST        # override with cfg.consist
var car_len := CAR_L             # override with cfg.car_len
var car_gap := CAR_GAP           # override with cfg.car_gap
var _armed := true    # false after stopping at the platform until the set clears it
var _path: Array = PATH
var _x := X
var _curve_r := 0.0             # 0 keeps the old straight shuttle; set from cfg "curve_r"
var _curve_ext := 0.0           # east tunnel run past the curve exit, cfg "curve_ext"
var _stop := STOP_Z
var _gate: Array = GATE_Z
var doors_open := false
var chimes := 0                # chime placeholder: counts the beats until Hotaru's door chime asset lands
var phase := "run"             # run, arrive, doors, wait, close, depart
var _seq: Array = []           # [[step, seconds], ...] played out by _tick_seq
var _seq_t := 0.0
var _board: Label3D = null
var _chime_p: AudioStreamPlayer3D = null
var _horn_p: AudioStreamPlayer3D = null
var horns := 0                         # horn presses, for tests and the network
# Dance car music (Hotaru music loops v1). techno_128 is Marwan's pick, so it is the default and the picker
# cycles through the rest in this order.
const DANCE_SONGS := ["techno_128", "house_124", "lofi_84", "pop_132"]
const DANCE_CLIPS := ["dance_bounce", "dance_sway", "dance_spin"]
const DANCE_DIR := "res://assets/audio/music/dance/"
var _music: AudioStreamPlayer3D = null
var song := 0                          # index into DANCE_SONGS
var music_on := false
var dance_clip := 0                    # index into DANCE_CLIPS
# Seat and berth anchors from data/train_b2_anchors.json, kept in car-local space and turned into world space on
# demand, so they follow the set wherever it is.
var _seats: Array = []                 # [{car: int, local: Vector3, yaw: float, kind: String}]
var _berths: Array = []                # same, from sleep_anchors
var _ebs: Array = []                   # per-car emergency brake handles, same idea
var _gangways: Array = []              # per-car gangway doorways, closed while coupled and open while uncoupled
var _bays: Array = []                  # per car: [{z0, z1, side}] doorway openings in car-local z, from the anchors file
var detached: Array = []               # cars cut off from the set, kept on the rails with their own collider
var gangway_open := false              # gangway doors follow the coupling: shut while coupled
var deck: Array = []           # [z0, z1] platform deck at this station (cfg "deck")
var stop_bias := 0.0           # shift the stopped set along z so the overhang lands where nothing clips (cfg "stop_bias")
var car_doors: Array = []      # per car: selective door operation, only the cars standing at the deck open
var bay_open: Array = []        # per car: per bay, true only for a bay actually over the platform deck
var eb := false                # emergency brake latched from the cab or a carriage: the set does not move
var service_brake := false     # service brake held: the set stands still until released
var speed_mul := 1.0           # throttle position, 0.3 to 1.5 of the line speed
var net_driven := false        # true on a client: the host owns the movement, this set only plays it back
var player: Node3D = null
var _riding := false
var _ride_car := 0
var _ride_local := Vector3.ZERO   # where the rider stands, in the riding car's own space
var _ride_world := Vector3.ZERO   # where that spot was in world space at the last carry
var _prev_pos := Vector3.ZERO
var board_pos := Vector3.ZERO
var board_yaw := 0.0

func build() -> void:
	crossing = get_parent().get("crossing")
	if cfg.has("path"): _path = cfg.path
	if cfg.has("x"): _x = float(cfg.x)
	if cfg.has("stop"): _stop = float(cfg.stop)
	if cfg.has("gate_z"): _gate = cfg.gate_z
	if cfg.has("consist"): cars = cfg.consist
	if cfg.has("deck"): deck = cfg.deck
	if cfg.has("stop_bias"): stop_bias = float(cfg.stop_bias)
	if cfg.has("car_len"): car_len = float(cfg.car_len)
	if cfg.has("curve_r"): _curve_r = float(cfg.curve_r)
	if cfg.has("curve_ext"): _curve_ext = float(cfg.curve_ext)
	if cfg.has("car_gap"): car_gap = float(cfg.car_gap)
	z = _path[_path.size() - 1][0]; dir = -1.0
	_make_audio()
	if cfg.has("board_pos"): board_pos = cfg.board_pos
	if cfg.has("board_yaw"): board_yaw = float(cfg.board_yaw)
	if cfg.has("board_pos"): _make_board()
	_load_anchors()
	for i in cars.size():
		_make_car(i, Color(0.87, 0.88, 0.89), i == 0)
		car_doors.append(false)
		bay_open.append([])
	_make_bridges()
	_place()

# Doorway openings from Hotaru's anchors: the two leaves of a bay are 0.512 m wide and meet when shut, so the
# opening runs from the outer edge of one leaf to the outer edge of the other. The car shell is built around them.
func _door_bays(doors: Array) -> Array:
	var spans := {}
	for dr in doors:
		var key: String = str(dr.get("side", "")) + "/" + str(int(dr.get("bay", 0)))
		var co: Array = dr.get("closed_origin", [])
		if co.size() != 3: continue
		var cz: float = float(co[2])
		var sp: Array = spans.get(key, [1e9, -1e9])
		sp[0] = minf(sp[0], cz); sp[1] = maxf(sp[1], cz)
		spans[key] = sp
	var out: Array = []
	for key in spans:
		var sp: Array = spans[key]
		out.append({"z0": sp[0] - 0.256, "z1": sp[1] + 0.256, "side": str(key).split("/")[0]})
	out.sort_custom(func(a, b): return float(a.z0) < float(b.z0))
	return out

# Side and end walls, so the body is solid and the only way in is through a doorway. Without them the player
# walked straight through the car side and could end up standing in a car he never boarded.
func _make_shell(car: Node3D, i: int) -> void:
	var sb := StaticBody3D.new(); sb.name = "Shell"; car.add_child(sb)
	var yc := 2.05; var h := 1.90                  # floor 1.10 to roof 3.00
	var zs: float = -car_len * 0.5 + 0.06; var ze: float = car_len * 0.5 - 0.06
	for side in [-1.0, 1.0]:
		var x: float = side * 1.40
		var gaps: Array = []
		for b in _bays[i]:
			var bx: float = -1.0 if str(b.side) == "left" else 1.0
			if bx == side: gaps.append(Vector2(float(b.z0), float(b.z1)))
		gaps.sort_custom(func(a, b): return a.x < b.x)
		var cursor := zs
		for g in gaps:
			if g.x > cursor: _shell_box(sb, Vector3(x, yc, (cursor + g.x) * 0.5), Vector3(0.10, h, g.x - cursor))
			cursor = maxf(cursor, g.y)
		if cursor < ze: _shell_box(sb, Vector3(x, yc, (cursor + ze) * 0.5), Vector3(0.10, h, ze - cursor))
	# end walls, each with a gangway doorway in the middle: a rider has to be able to walk into the next car
	for s in [-1.0, 1.0]:
		var ez: float = s * (car_len * 0.5 - 0.05)
		var side_w: float = (2.80 - GANG_W) * 0.5
		for sx in [-1.0, 1.0]:
			_shell_box(sb, Vector3(sx * (GANG_W * 0.5 + side_w * 0.5), yc, ez), Vector3(side_w, h, 0.10))

func _shell_box(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = size; cs.shape = bs; cs.position = pos
	body.add_child(cs)

# One plate per coupling so the gangway is walkable across the 0.4 m gap between two cars. It is a rigid plate that
# follows the midpoint and the mean heading of the two cars, so it sits level across the coupling on the straight and
# leans with the set on the curve instead of leaving a hole.
func _make_bridges() -> void:
	for i in _cars.size() - 1:
		var b := StaticBody3D.new(); b.name = "Gangway%d" % i
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
		bs.size = Vector3(GANG_W, 0.12, car_gap + 0.5); cs.shape = bs; cs.position = Vector3(0.0, -0.06, 0.0)
		b.add_child(cs)
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bs.size
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.17, 0.18, 0.20)
		mi.mesh = bm; mi.material_override = mat; mi.position = Vector3(0.0, -0.06, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(mi)
		_bridge_shapes.append(bs); _bridge_meshes.append(bm)
		add_child(b); _bridges.append(b)
		_make_bellows(i)

# One bellows per coupling: floor, two walls and a roof, built unit-length in z and stretched to the live gap every
# frame. Visual only - the rider is carried by the ride system and the plate collider, so nothing here can trap him.
func _make_bellows(i: int) -> void:
	var g := Node3D.new(); g.name = "Bellows%d" % i
	var mat := StandardMaterial3D.new(); mat.albedo_color = BELLOW_INK; mat.roughness = 0.95
	var w2: float = BELLOW_W * 0.5
	# The four pieces are one mesh and one material: they all run 1.0 long in z and scale together with the live
	# gap, so a single draw does the work of four and the tube looks the same.
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in [[Vector3(BELLOW_W, 0.10, 1.0), Vector3(0.0, -0.05, 0.0)],
			[Vector3(0.07, BELLOW_H, 1.0), Vector3(-w2 - 0.035, BELLOW_H * 0.5, 0.0)],
			[Vector3(0.07, BELLOW_H, 1.0), Vector3(w2 + 0.035, BELLOW_H * 0.5, 0.0)],
			[Vector3(BELLOW_W + 0.14, 0.07, 1.0), Vector3(0.0, BELLOW_H, 0.0)]]:
		_box_into(st, piece[1], piece[0], Color.WHITE)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	add_child(g); _bellows.append(g)

func _place_bridges() -> void:
	for i in _bridges.size():
		if i + 1 >= _cars.size(): break
		var a: Node3D = _cars[i]
		var c: Node3D = _cars[i + 1]
		var pa: Vector3 = a.to_global(Vector3(0.0, 1.10, car_len * 0.5))
		var pb: Vector3 = c.to_global(Vector3(0.0, 1.10, -car_len * 0.5))
		var mid: Vector3 = (pa + pb) * 0.5
		var yaw: float = lerp_angle(a.global_rotation.y, c.global_rotation.y, 0.5)
		(_bridges[i] as Node3D).global_transform = Transform3D(Basis(Vector3.UP, yaw), mid)
		# on a curve the two cars swing apart at the coupling: the gap is wider than car_gap, so the plate is stretched
		# to the distance between the two floor points instead of being a fixed 0.9 m that leaves a hole under him
		var gap_len: float = pa.distance_to(pb) + 0.5
		if i < _bridge_shapes.size():
			(_bridge_shapes[i] as BoxShape3D).size = Vector3(GANG_W, 0.12, gap_len)
			(_bridge_meshes[i] as BoxMesh).size = Vector3(GANG_W, 0.12, gap_len)
		if i < _bellows.size():
			# the tube runs from one car's doorway to the other car's doorway, not along the mean heading: on the curve
			# the two openings sit side by side, and a tube down the mean heading covers one of them instead of framing it
			var dv: Vector3 = pb - pa
			var run: float = dv.length() + BELLOW_OVER * 2.0
			var byaw: float = atan2(dv.x, dv.z) if dv.length() > 0.01 else yaw
			(_bellows[i] as Node3D).global_transform = Transform3D(Basis(Vector3.UP, byaw) * Basis.from_scale(Vector3(1.0, 1.0, run)), mid)

func _make_car(i: int, body_col: Color, cab: bool) -> void:
	var car := Node3D.new(); car.name = "Car%d" % i; add_child(car); _cars.append(car)
	# walkable floor: the cars have no colliders of their own yet, so the player would fall through the saloon
	var sb := StaticBody3D.new(); sb.name = "Solid"; car.add_child(sb)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(2.80, 0.12, car_len); cs.shape = bs; cs.position = Vector3(0.0, 1.04, 0.0)
	sb.add_child(cs)
	if i < _bays.size() and not _bays[i].is_empty(): _make_shell(car, i)
	if i < cars.size() and ResourceLoader.exists(DIR_M + str(cars[i]) + ".glb"):
		# Hotaru's model: body (window openings cut out), glass as its own pass, interior lining as its own mesh
		for suffix in ["", "_glass", "_lining", "_trim"]:
			var path: String = DIR_M + str(cars[i]) + suffix + ".glb"
			if not ResourceLoader.exists(path): continue
			var inst: Node3D = (load(path) as PackedScene).instantiate()
			for g in inst.find_children("*", "GeometryInstance3D", true, false):
				var gi := g as GeometryInstance3D
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if suffix == "_glass":
					var m: Material = gi.material_override if gi.material_override != null else gi.get_surface_override_material(0)
					if m is BaseMaterial3D:
						var bm := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
						bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						bm.cull_mode = BaseMaterial3D.CULL_DISABLED
						bm.roughness = 0.06
						bm.metallic = 0.0
						gi.material_override = bm
			car.add_child(inst)
		_make_end(car, i, cars.size())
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
	_make_end(car, i, cars.size())

# Hotaru's cars carry no end detail: the outer face of a set was a blank panel, and in the dip tunnel on the Economy
# tier (no shadows, no glow) it read as a flat grey box. Tail lamps, a number plate and the coupler are built here
# from primitives, one mesh for the lamps and one for the plate and coupler, so a set costs four draws in total and
# nothing per car in between.
const END_LAMP_RED := Color(0.92, 0.13, 0.11)
const END_LAMP_WHITE := Color(1.0, 0.96, 0.86)

func _make_end(car: Node3D, i: int, count: int) -> void:
	var front: bool = i == 0
	var rear: bool = i == count - 1
	if not front and not rear: return
	# the model's own end plane and width, measured off the car's meshes: the body reaches further out than car_len / 2
	var lo := Vector3(INF, INF, INF); var hi := Vector3(-INF, -INF, -INF)
	for g in car.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0: continue
		var a: AABB = mi.global_transform * mi.mesh.get_aabb()
		for cx in [a.position.x, a.end.x]:
			for cy in [a.position.y, a.end.y]:
				for cz in [a.position.z, a.end.z]:
					var l: Vector3 = car.to_local(Vector3(cx, cy, cz))
					lo = Vector3(minf(lo.x, l.x), minf(lo.y, l.y), minf(lo.z, l.z))
					hi = Vector3(maxf(hi.x, l.x), maxf(hi.y, l.y), maxf(hi.z, l.z))
	if lo.x == INF: return
	var s: float = -1.0 if front else 1.0
	var face: float = (lo.z if front else hi.z)
	var half_w: float = minf(maxf(-lo.x, hi.x), 1.45)
	var lamps := SurfaceTool.new(); lamps.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-half_w + 0.26, half_w - 0.26]:
		_box_into(lamps, Vector3(sx, 1.32, face + s * 0.07), Vector3(0.26, 0.20, 0.12))
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = END_LAMP_WHITE if front else END_LAMP_RED
	lamp_mat.emission_enabled = true
	lamp_mat.emission = END_LAMP_WHITE if front else END_LAMP_RED
	lamp_mat.emission_energy_multiplier = 2.4
	lamp_mat.roughness = 0.3
	var lm := MeshInstance3D.new(); lm.name = "EndLamps"; lm.mesh = lamps.commit()
	lm.material_override = lamp_mat; lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(lm)
	var det := SurfaceTool.new(); det.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_into(det, Vector3(0.0, 0.60, face + s * 0.22), Vector3(0.40, 0.36, 0.44), Color(0.15, 0.15, 0.17))          # coupler
	_box_into(det, Vector3(0.0, 2.34, face + s * 0.05), Vector3(0.50, 0.16, 0.04), Color(0.90, 0.90, 0.86))          # number plate on the end door
	var det_mat := StandardMaterial3D.new()
	det_mat.vertex_color_use_as_albedo = true; det_mat.roughness = 0.7
	var dm := MeshInstance3D.new(); dm.name = "EndDetail"; dm.mesh = det.commit()
	dm.material_override = det_mat; dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(dm)

# One box into a SurfaceTool, flat shaded, optional vertex colour.
func _box_into(st: SurfaceTool, c: Vector3, sz: Vector3, col := Color.WHITE) -> void:
	var h := sz * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
	]
	for f in faces:
		var n: Vector3 = f[0]; var u: Vector3 = f[1]; var v: Vector3 = f[2]
		var hu: float = absf(u.x) * h.x + absf(u.y) * h.y + absf(u.z) * h.z
		var hv: float = absf(v.x) * h.x + absf(v.y) * h.y + absf(v.z) * h.z
		var hn: float = absf(n.x) * h.x + absf(n.y) * h.y + absf(n.z) * h.z
		var base: Vector3 = c + n * hn
		var p0: Vector3 = base - u * hu - v * hv
		var p1: Vector3 = base + u * hu - v * hv
		var p2: Vector3 = base + u * hu + v * hv
		var p3: Vector3 = base - u * hu + v * hv
		for q in [p0, p1, p2, p0, p2, p3]:
			st.set_color(col); st.set_normal(n); st.add_vertex(q)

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

# Pose at arc coordinate u. On the straight leg u is the world z, and it keeps counting along the left curve and
# the east tunnel, so every z-based rule (the deck, the gates, the station stop) still reads the same there.
func _pose(u: float) -> Dictionary:
	var y0: float = _y_at(u)
	if _curve_r <= 0.0 or u <= CURVE_Z:
		var dy: float = _y_at(u + car_len * 0.5) - _y_at(u - car_len * 0.5)
		return {"p": Vector3(_x, y0, u), "turn": 0.0, "slope": dy / car_len}
	var s: float = u - CURVE_Z
	var arc: float = _curve_r * PI * 0.5
	if s <= arc:
		var a: float = s / _curve_r
		return {"p": Vector3(_x + _curve_r * (1.0 - cos(a)), y0, CURVE_Z + _curve_r * sin(a)), "turn": a, "slope": 0.0}
	return {"p": Vector3(_x + _curve_r + (s - arc), y0, CURVE_Z + _curve_r), "turn": PI * 0.5, "slope": 0.0}

# Far end of the line, in the same coordinate: the path end plus the curve and the stretch of east tunnel.
func _u_max() -> float:
	if _curve_r <= 0.0: return _path[_path.size() - 1][0]
	return CURVE_Z + _curve_r * PI * 0.5 + _curve_ext

func _place() -> void:
	var base: float = 0.0 if dir < 0.0 else PI
	var lead: Dictionary = _pose(z)
	position = lead.p
	rotation = Vector3(0.0, base + float(lead.turn), 0.0)
	for i in _cars.size():
		var c := _cars[i] as Node3D
		var cu: float = z - dir * (car_len / 2.0 + float(i) * (car_len + car_gap))
		var po: Dictionary = _pose(cu)
		# every car carries its own heading and pitch: on the curve the set bends, so the lead car's yaw alone
		# cannot describe the cars behind it
		var b := Basis.from_euler(Vector3(atan(float(po.slope) * dir), base + float(po.turn), 0.0))
		c.global_transform = Transform3D(b, (po.p as Vector3) + Vector3(0.0, RAIL_HEAD, 0.0))
	# A coupler keeps the two car ends a fixed distance apart. Placing each car on its own path point let every car
	# swing away from its neighbour on the outside of a bend: the ends came out 1.9 m and 2.5 m apart on the curve,
	# which no gangway can bridge. Walk the consist and pull each car back until its near end sits car_gap from the
	# previous car's far end, so the set rides the curve like a train instead of like beads on a string.
	for i in range(1, _cars.size()):
		var pv: Node3D = _cars[i - 1]
		var cc: Node3D = _cars[i]
		var pf: Vector3 = pv.global_transform * Vector3(0.0, 0.0, car_len * 0.5)
		var cr: Vector3 = cc.global_transform * Vector3(0.0, 0.0, -car_len * 0.5)
		var v: Vector3 = cr - pf
		if v.length() > 0.001:
			var err: Vector3 = v - v.normalized() * car_gap
			for j in range(i, _cars.size()):
				var gt: Transform3D = (_cars[j] as Node3D).global_transform
				gt.origin -= err
				(_cars[j] as Node3D).global_transform = gt
	_place_bridges()
	var prev := _prev_pos
	_prev_pos = position
	_carry_player(prev)
	_update_gates()

# Hand the rider to the car he just walked into through the gangway, keeping his world position.
func _switch_car(i: int) -> void:
	_ride_car = i
	var c: Node3D = _cars[i]
	_ride_local = c.to_local(player.global_position)
	_ride_world = player.global_position

# True when the point (car-local) stands in a door bay whose doors are open on that side, so it can be walked through.
func _open_bay_at(car_i: int, lp: Vector3) -> bool:
	if car_i < 0 or car_i >= car_doors.size() or not bool(car_doors[car_i]): return false
	if car_i >= _bays.size(): return false
	var want: String = "left" if lp.x < 0.0 else "right"
	var flags: Array = bay_open[car_i] if car_i < bay_open.size() else []
	for bi in _bays[car_i].size():
		var b: Dictionary = _bays[car_i][bi]
		if str(b.side) != want: continue
		if not (bi < flags.size() and bool(flags[bi])): continue
		if lp.z > float(b.z0) and lp.z < float(b.z1): return true
	return false

# A rider is carried by the car it stands in: every frame the car's own motion is added to the player's
# position, so walking inside the saloon still works, and the body is kept inside the car and on its floor.
# The floor is a static collider that is teleported with the car, so a body left standing on it is not carried.
func _carry_player(_prev: Vector3) -> void:
	if player == null: return
	var p: Vector3 = player.global_position
	if not _riding:
		# boarding: the player is inside a car, on its floor. The car side is solid, so the only way in is a doorway.
		for i in _cars.size():
			var c := _cars[i] as Node3D
			var cp := c.global_position
			if absf(p.x - cp.x) <= 1.06 and absf(p.z - cp.z) <= car_len * 0.5 - 0.2 and p.y > cp.y + 0.6 and p.y < cp.y + 2.4:
				_riding = true
				_ride_car = i
				_ride_local = c.to_local(p)
				_ride_world = c.to_global(_ride_local)
				if player.get("riding") != null: player.riding = true
				break
		if not _riding and doors_open:
			# Marwan's phone report: he stood at the platform and could not get in. Walking up to an open doorway
			# of a car at the deck is enough now: he is put on the floor just inside the nearest bay instead of
			# having to thread the 1 m opening with a touchscreen joystick.
			for i in _cars.size():
				if not bool(car_doors[i]): continue
				var c2 := _cars[i] as Node3D
				var lp2: Vector3 = c2.to_local(p)
				if absf(lp2.x) > 2.0 or lp2.y < 0.6 or lp2.y > 2.4: continue
				var bays: Array = _bays[i] if i < _bays.size() else []
				var bfl: Array = bay_open[i] if i < bay_open.size() else []
				for bi in bays.size():
					var by: Dictionary = bays[bi]
					if not (bi < bfl.size() and bool(bfl[bi])): continue
					if lp2.z < float(by.z0) - 0.30 or lp2.z > float(by.z1) + 0.30: continue
					_riding = true
					_ride_car = i
					_ride_local = Vector3(-signf(lp2.x) * 0.75, 1.10, clampf(lp2.z, float(by.z0) + 0.30, float(by.z1) - 0.30))
					_ride_world = c2.to_global(_ride_local)
					if player.has_method("teleport"): player.teleport(_ride_world)
					else: player.global_position = _ride_world
					if player.get("riding") != null: player.riding = true
					break
				if _riding: break
		if not _riding: return
	if _ride_car < 0 or _ride_car >= _cars.size():   # the car we rode in was uncoupled: stop riding instead of indexing past the set
		_riding = false
		_release()
		return
	var car := _cars[_ride_car] as Node3D
	# 1. the car's rigid motion, added to the body: his own walking is left alone
	var want: Vector3 = car.to_global(_ride_local)
	var delta: Vector3 = want - _ride_world
	if delta.length_squared() > 0.0: _carry(delta)
	# 2. keep the rider inside the saloon and on its floor (the cars carry no wall colliders)
	var lp: Vector3 = car.to_local(player.global_position)
	if lp.y > 4.2:                      # lifted clear above the car (a teleport, an uncoupling): no longer riding
		_riding = false
		_release()
		return
	# an open door bay is a way out: inside one the body is not held against the side wall, and crossing the sill
	# ends the ride. Before this the clamp pushed the player back into the saloon even with the doors open, so the
	# only way off the train was the button, and the button only works from a car whose doors are open.
	var bay_exit := _open_bay_at(_ride_car, lp)
	if bay_exit and absf(lp.x) > 1.45:
		_riding = false
		_release()
		return
	if not bay_exit:
		lp.x = clampf(lp.x, -1.06, 1.06)                 # inside the side walls (capsule radius 0.27, wall inner face 1.35)
	# the gangway doorway: walking through it hands the rider to the neighbouring car instead of stopping at the end.
	# Inside the doorway the body may stand past the end plane, over the coupling plate, so the hand-over keeps his
	# world position: he steps across the coupling instead of being pulled back into the saloon and then jumping.
	if absf(lp.x) < GANG_W * 0.5 - 0.05:
		if lp.z > car_len * 0.5 + 0.15 and _ride_car + 1 < _cars.size():
			_switch_car(_ride_car + 1)
			return
		if lp.z < -car_len * 0.5 - 0.15 and _ride_car > 0:
			_switch_car(_ride_car - 1)
			return
		lp.z = clampf(lp.z, -car_len * 0.5 - 0.45, car_len * 0.5 + 0.45)
	else:
		lp.z = clampf(lp.z, -car_len * 0.5 + 0.42, car_len * 0.5 - 0.42)
	lp.y = 1.10                         # the car floor surface, 1.10 m above the car origin
	var fixed: Vector3 = car.to_global(lp)
	var corr: Vector3 = fixed - player.global_position
	if corr.length_squared() > 0.0000001: _carry(corr)
	_ride_local = lp
	_ride_world = fixed

# Move the rider with the car without touching the walk state: teleport() clears the input and skips two
# physics steps, and doing that every frame froze the player in the doorway.
func _carry(d: Vector3) -> void:
	if player.has_method("carry"): player.carry(d)
	else: player.global_position += d

# A rider can step out at an open door: place them on the platform side of the car they are in.
func is_riding() -> bool:
	return _riding

func _release() -> void:
	if player != null and player.get("riding") != null: player.riding = false

# A rider steps out only from a car that stands at the deck with its doors open. From an off-platform car the
# step out lands beside the track: at the north-bound stop the cab car itself stands in the S2 hall.
func can_get_off() -> bool:
	if not _riding: return false
	if _ride_car < 0 or _ride_car >= _cars.size() or _ride_car >= car_doors.size(): return false
	if _ride_car < bay_open.size():
		for f in bay_open[_ride_car]:
			if bool(f): return true
		return false
	return bool(car_doors[_ride_car])

# Step out beside the nearest bay that is actually over the platform. Beside the car centre instead put the
# rider past the hall floor whenever only one bay of his car was on the deck.
func get_off() -> void:
	if not can_get_off(): return
	var car := _cars[_ride_car] as Node3D
	var cp: Vector3 = car.global_position
	var out := Vector3(cp.x - 2.4, cp.y + 1.05, cp.z)
	var bays: Array = _bays[_ride_car] if _ride_car < _bays.size() else []
	var flags: Array = bay_open[_ride_car] if _ride_car < bay_open.size() else []
	var best := 1e9
	for bi in bays.size():
		if not (bi < flags.size() and bool(flags[bi])): continue
		var b: Dictionary = bays[bi]
		var mid: float = (float(b.z0) + float(b.z1)) * 0.5
		var wp: Vector3 = car.to_global(Vector3(0.0, 0.0, mid))
		var d: float = absf(wp.z - _ride_world.z)
		if d < best:
			best = d
			var sx: float = -2.4 if str(b.side) == "left" else 2.4
			out = Vector3(wp.x + sx, cp.y + 1.05, wp.z)
	_riding = false
	_release()
	if player != null and player.has_method("teleport"):
		player.teleport(out)

func _update_gates() -> void:
	if crossing == null or _gate.is_empty(): return
	var rear: float = z - dir * span()
	var lo: float = minf(z, rear); var hi: float = maxf(z, rear)
	crossing.set_crossing_closed(lo < _gate[1] and hi > _gate[0])

# one tick of the service; public so tests can drive it without waiting in real time
func step(dt: float) -> void:
	if eb or service_brake:
		_place()
		return
	if not _seq.is_empty():
		_tick_seq(dt)
		_place()
		return
	if dwell > 0.0:
		dwell -= dt
		if dwell <= 0.0: _armed = true
		_place()
		return
	var nz: float = z + dir * SPEED * speed_mul * dt
	# platform stop: hold at S2 while the set is heading north, and again on the way back south
	var sz: float = stop_z_for(dir)
	if _armed and ((dir < 0.0 and z > sz and nz <= sz) or (dir > 0.0 and z < sz and nz >= sz)):
		z = sz; dwell = 0.0; _armed = false
		_start_station_stop()
		_place()
		return
	z = nz
	if phase == "depart" and absf(z - stop_z_for(dir)) > 10.0: phase = "run"
	if dir < 0.0 and z <= _path[0][0]:
		z = _path[0][0]; dir = 1.0
	elif dir > 0.0 and z >= _u_max():
		z = _u_max(); dir = -1.0
	_place()

# ---- cab controls ----
func set_emergency_brake(on: bool) -> void:
	eb = on
	if on:
		_set_doors(false)
		_armed = true

func set_service_brake(on: bool) -> void:
	service_brake = on

# Manual door control from the cab: the station sequence still owns the stop, this just lets the driver open or
# close the doors while the set stands there.
func set_doors_manual(open: bool) -> void:
	_set_doors(open)

func nudge_speed(step_dir: int) -> void:
	speed_mul = clampf(speed_mul + 0.15 * float(step_dir), 0.3, 1.5)

# Total length of the set, couplers included: n cars and n-1 gaps.
func span() -> float:
	return float(_cars.size()) * car_len + float(maxi(_cars.size() - 1, 0)) * car_gap

# Centre of car i in the same local frame _place() uses (z of the leading end is 0).
func car_offset(i: int) -> float:
	return -(car_len / 2.0 + float(i) * (car_len + car_gap))

# state for tests and reports
func state() -> Dictionary:
	return {"z": z, "y": position.y, "dir": dir, "dwell": dwell, "gates": crossing != null and crossing.get("_x_closed")}


# Station stop, as Marwan asked for it: chime three times, doors open, wait, chime three times, doors close, depart.
func _start_station_stop() -> void:
	phase = "arrive"
	_seq = [["chime", 0.2], ["open", 1.6], ["wait", DWELL], ["horn", 2.2], ["horn", 2.2], ["horn", 2.2], ["close", 1.6]]
	_seq_t = 0.0

func _tick_seq(dt: float) -> void:
	_seq_t += dt
	while not _seq.is_empty() and _seq_t >= float(_seq[0][1]):
		_seq_t -= float(_seq[0][1])
		var what: String = _seq[0][0]
		_seq.pop_front()
		match what:
			"chime": _chime()
			"horn": horn()
			"open": _set_doors(true); phase = "doors"
			"wait": phase = "wait"
			"close": _set_doors(false); phase = "depart"
	if _seq.is_empty():
		phase = "depart"
		_armed = true

# Where the leading end has to be for the set to stand at the deck. The set is longer than the deck, so it is
# pushed flush against the deck's south edge and the overhang goes north: into the cover tunnel at S1 and into
# the jog bore at S2. That is the only side where nothing clips, because the ramp starts at the south edge of
# both decks. Without a deck the old behaviour holds and the leading end stops at the platform centre.
func stop_z_for(d: float) -> float:
	if deck.size() != 2: return _stop
	var bias := stop_bias
	if not cfg.has("stop_bias"):
		bias = (float(deck[1]) - float(deck[0])) / 2.0 - span() / 2.0
	return (float(deck[0]) + float(deck[1])) / 2.0 + bias + d * span() / 2.0

# World z of car i's centre at the current position.
func car_world_z(i: int) -> float:
	return z + dir * car_offset(i)

# Selective door operation: a car opens only when it stands at the deck, so a set longer than the platform
# leaves its off-platform cars shut and the player walks through the gangways.
func _bay_at_deck(i: int, b: Dictionary) -> bool:
	if deck.size() != 2: return true
	if i < 0 or i >= _cars.size(): return false
	var car := _cars[i] as Node3D
	var bz: float = car.to_global(Vector3(0.0, 0.0, (float(b.z0) + float(b.z1)) * 0.5)).z
	return bz > float(deck[0]) and bz < float(deck[1])

func bay_at_deck(i: int, bay_i: int) -> bool:
	if i < 0 or i >= _bays.size() or bay_i < 0 or bay_i >= _bays[i].size(): return false
	return _bay_at_deck(i, _bays[i][bay_i])

func car_at_deck(i: int) -> bool:
	if deck.size() != 2: return true
	var c: float = car_world_z(i)
	if c > float(deck[0]) and c < float(deck[1]): return true
	# a car half at the platform keeps a door beside the deck: open it rather than locking the rider in
	if i < _bays.size() and i < _cars.size():
		for b in _bays[i]:
			if _bay_at_deck(i, b): return true
	return false

# A bay opens only when that bay itself stands over the platform. A car whose one bay is at the deck does not
# open the other three: on a 65 m set at a 36 m platform those hang over the track bed, and stepping out of one
# drops the rider past the hall floor.
func _set_doors(open: bool) -> void:
	while bay_open.size() < car_doors.size(): bay_open.append([])
	for i in car_doors.size():
		var bays: Array = _bays[i] if i < _bays.size() else []
		var flags: Array = []
		for b in bays:
			flags.append(open and _bay_at_deck(i, b))
		bay_open[i] = flags
		car_doors[i] = false
		for f in flags:
			if bool(f): car_doors[i] = true
	doors_open = false
	for v in car_doors:
		if v: doors_open = true

# Hotaru's door chime: one beat per call, three on arrival and three before departure.
func _chime() -> void:
	chimes += 1
	if _chime_p != null: _chime_p.play()

# The set's state as the host sends it: position, heading, doors, brake and the two sound counters.
func net_state() -> Dictionary:
	return {"z": z, "dir": dir, "dwell": dwell, "doors": doors_open, "eb": eb,
		"horns": horns, "chimes": chimes, "cars": _cars.size(), "phase": phase}

# Play the host's state on a client: the same movement, doors and sounds, without running the local simulation.
func apply_net(s: Dictionary) -> void:
	z = float(s.get("z", z))
	dir = float(s.get("dir", dir))
	dwell = float(s.get("dwell", dwell))
	eb = bool(s.get("eb", eb))
	var h: int = int(s.get("horns", horns))
	var c: int = int(s.get("chimes", chimes))
	if h > horns and _horn_p != null: _horn_p.play()
	if c > chimes and _chime_p != null: _chime_p.play()
	horns = h; chimes = c
	_set_doors(bool(s.get("doors", doors_open)))
	phase = str(s.get("phase", phase))
	_place()

# Hotaru's horn. Called by the cab horn button and by the network when the other player presses it.
func horn() -> void:
	horns += 1
	if _horn_p != null: _horn_p.play()

# ---- seat and berth anchors ----
func _load_anchors() -> void:
	_seats.clear(); _berths.clear(); _bays.clear()
	for i in cars.size(): _bays.append([])
	var path := "res://data/train_b2_anchors.json"
	if not FileAccess.file_exists(path): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d == null or not d.has("cars"): return
	for i in cars.size():
		var nm: String = str(cars[i])
		if not d.cars.has(nm): continue
		var c: Dictionary = d.cars[nm]
		_bays[i] = _door_bays(c.get("doors", []))
		for s2 in c.get("seats", []):
			var sp: Array = s2.get("sit_point", [])
			if sp.size() == 3:
				_seats.append({"car": i, "local": Vector3(float(sp[0]), float(sp[1]), float(sp[2])), "yaw": float(s2.get("yaw", 0.0)), "kind": str(s2.get("kind", ""))})
		for s2 in c.get("emergency_brakes", []):
			var ep: Array = s2.get("pos", [])
			if ep.size() == 3:
				_ebs.append({"car": i, "local": Vector3(float(ep[0]), float(ep[1]), float(ep[2])), "radius": float(s2.get("radius", 0.4)), "pulled": false})
		for s2 in c.get("sleep_anchors", []):
			var sp: Array = s2.get("sleep_point", s2.get("sit_point", []))
			if sp.size() == 3:
				_berths.append({"car": i, "local": Vector3(float(sp[0]), float(sp[1]), float(sp[2])), "yaw": float(s2.get("yaw", 0.0)), "kind": str(s2.get("kind", ""))})

# Nearest emergency brake handle in a car, in world space.
func nearest_eb(p: Vector3, reach := 2.0) -> Dictionary:
	var best := {}
	var bd := reach
	for a2 in _ebs:
		var i: int = int(a2.car)
		if i >= _cars.size(): continue
		var wp: Vector3 = (_cars[i] as Node3D).to_global(a2.local)
		var d: float = Vector2(wp.x - p.x, wp.z - p.z).length()
		if d < bd:
			bd = d
			best = {"pos": wp, "car": i, "index": _ebs.find(a2), "dist": d}
	return best

func eb_count() -> int:
	return _ebs.size()

# Pull a carriage emergency brake: the set stops, exactly like the cab handle, and the handle stays pulled until
# the driver resets it from the cab.
func pull_eb(index: int) -> void:
	if index < 0 or index >= _ebs.size(): return
	_ebs[index].pulled = true
	set_emergency_brake(true)

func any_eb_pulled() -> bool:
	for a2 in _ebs:
		if bool(a2.pulled): return true
	return false

func reset_ebs() -> void:
	for a2 in _ebs:
		a2.pulled = false
	set_emergency_brake(false)

# ---- coupling ----
# Cut the rear car off. It keeps its own transform, its own collider and stays where it was left on the rails,
# and the set carries on with one car fewer.
func uncouple() -> bool:
	if _cars.size() < 2: return false
	var car: Node3D = _cars.pop_back()
	var gt: Transform3D = car.global_transform
	car.get_parent().remove_child(car)
	get_parent().add_child(car)
	car.global_transform = gt
	car.owner = null
	detached.append(car)
	car_doors.pop_back()
	gangway_open = true
	_armed = true
	_place()
	return true

# Couple the nearest detached car back on, if it is standing within a metre of the rear of the set.
func couple() -> bool:
	if detached.is_empty() or _cars.is_empty(): return false
	var back_z: float = z - dir * span()      # coupling face behind the set
	var front_z: float = z + dir * span()     # coupling face in front of the set
	var best: Node3D = null
	var at_front := false
	var bd := 1.5
	for c in detached:
		var cz: float = (c as Node3D).global_position.z
		for face in [back_z, front_z]:
			var near_end: float = cz - (car_len / 2.0) * (1.0 if cz > face else -1.0)
			var d: float = absf(near_end - face)
			if d < bd: bd = d; best = c; at_front = (face == front_z)
	if best == null: return false
	var gt: Transform3D = best.global_transform
	best.get_parent().remove_child(best)
	add_child(best)
	best.global_transform = gt
	if at_front:
		_cars.insert(0, best)
		z -= dir * car_len          # keep the old leading car where it stands
	else:
		_cars.append(best)
	detached.erase(best)
	car_doors.append(false)
	gangway_open = false
	_armed = true
	_place()
	return true

func car_count() -> int:
	return _cars.size()

func seat_count() -> int:
	return _seats.size()

func berth_count() -> int:
	return _berths.size()

# Nearest seat or berth to a world point, within reach. Empty when there is none.
func nearest_seat(p: Vector3, reach := 2.2) -> Dictionary:
	return _nearest(_seats, p, reach)

func nearest_berth(p: Vector3, reach := 2.2) -> Dictionary:
	return _nearest(_berths, p, reach)

func _nearest(list: Array, p: Vector3, reach: float) -> Dictionary:
	var best := {}
	var bd := reach
	for a2 in list:
		var i: int = int(a2.car)
		if i >= _cars.size(): continue
		var wp: Vector3 = (_cars[i] as Node3D).to_global(a2.local)
		var d: float = Vector2(wp.x - p.x, wp.z - p.z).length()
		if d < bd:
			bd = d
			best = {"pos": wp, "yaw": float(a2.yaw), "kind": str(a2.kind), "car": i, "dist": d}
	return best

# ---- dance car ----
# World position of the dance car floor, used by the dance prompt and by the network.
func dance_spot() -> Vector3:
	if _cars.is_empty(): return global_position
	var i: int = mini(3, _cars.size() - 1)
	return (_cars[i] as Node3D).to_global(Vector3(0.0, 1.10, 0.0))

# True when the player stands inside the dance car.
func in_dance_car(p: Vector3) -> bool:
	if _cars.size() < 4: return false
	var car: Node3D = _cars[3]
	var lp: Vector3 = car.to_local(p)
	return absf(lp.x) <= 1.44 and absf(lp.z) <= car_len / 2.0 - 0.3 and lp.y >= 0.9 and lp.y <= 2.5

func play_song(i := -1) -> void:
	if _music == null: return
	if i >= 0: song = posmod(i, DANCE_SONGS.size())
	var path: String = DANCE_DIR + str(DANCE_SONGS[song]) + ".ogg"
	if not ResourceLoader.exists(path): return
	var st: AudioStream = load(path)
	if st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = true
	_music.stream = st
	_music.play()
	music_on = true

func next_song() -> void:
	song = posmod(song + 1, DANCE_SONGS.size())
	play_song(song)

func stop_music() -> void:
	if _music != null: _music.stop()
	music_on = false

# Cycle the dance clip, so a player can pick the move as well as the track.
func next_dance() -> String:
	dance_clip = posmod(dance_clip + 1, DANCE_CLIPS.size())
	return str(DANCE_CLIPS[dance_clip])

func _make_audio() -> void:
	_chime_p = AudioStreamPlayer3D.new(); _chime_p.name = "Chime"
	_chime_p.unit_size = 14.0; _chime_p.max_distance = 70.0; _chime_p.volume_db = -4.0
	var cs: AudioStream = load("res://assets/audio/vehicles/train_chime.ogg")
	if cs != null: _chime_p.stream = cs
	add_child(_chime_p)
	_music = AudioStreamPlayer3D.new(); _music.name = "DanceMusic"
	_music.unit_size = 12.0; _music.max_distance = 60.0; _music.volume_db = -6.0
	add_child(_music)
	_horn_p = AudioStreamPlayer3D.new(); _horn_p.name = "Horn"
	_horn_p.unit_size = 24.0; _horn_p.max_distance = 140.0; _horn_p.volume_db = -2.0
	var hs: AudioStream = load("res://assets/audio/vehicles/train_horn.ogg")
	if hs != null: _horn_p.stream = hs
	add_child(_horn_p)

# Seconds until the leading end reaches the platform. Counts the station sequence too, so the board does not sit at 0 while the doors are open.
func eta() -> float:
	if not _seq.is_empty():
		var left := 0.0
		for s in _seq: left += float(s[1])
		return left - _seq_t
	if dwell > 0.0: return dwell
	var d: float = absf(_stop - z)
	var t: float = d / SPEED
	if (dir < 0.0 and _stop > z) or (dir > 0.0 and _stop < z): t += 2.0 * (absf(_u_max() - _path[0][0]) / SPEED)   # has to turn round at the far end first
	return t

func _make_board() -> void:
	_board = Label3D.new(); _board.name = "B2Board"
	_board.font_size = 96; _board.pixel_size = 0.006; _board.outline_size = 18
	_board.modulate = Color(0.08, 0.10, 0.12); _board.outline_modulate = Color(0.95, 0.96, 0.97)
	_board.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_board.text = "B2   --"
	_board.position = board_pos; _board.rotation_degrees.y = board_yaw
	_board.no_depth_test = false
	add_child(_board)

func _process(dt: float) -> void:
	if net_driven: return          # a client: the host's state arrives through apply_net()
	step(dt)
	if _board != null:
		var e := eta()
		_board.text = "B2  %ds" % int(ceil(e)) if e > 0.5 else "B2  NOW"
