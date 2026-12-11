extends Node3D
# Speed bumps: four types, simple geometry (no Hotaru model needed). Each bump has a visible mesh, a low collider (the player walks over it) and a vehicle effect:
# vehicles slow to a safe speed on the approach and ride up the profile (y offset), so the car and its camera bounce.
# types: hump (round, 0.10 m, 3.6 m), table (flat-top, 0.09 m, 1.5 m ramps + 6 m top, brick red), rumble (6 raised white strips, 0.025 m), cushion (4 pads, wheels land on them, 0.08 m)
# Placement is in PLACES: [type, x, z, travel_axis ("z" N-S or "x" E-W), width of the road]. The road centre is the bump centre (all road widths are 13 m).
const INK := Color(0.16, 0.16, 0.18)
const YEL := Color(0.96, 0.8, 0.12)
const WHT := Color(0.95, 0.95, 0.92)
const BRICK := Color(0.62, 0.3, 0.24)
const PLACES := [   # clear of the zebra stripes (district.gd puts them at about 7..10 m either side of each E-W road centre)
	["hump", -70, -20, "z"], ["hump", -70, -62, "z"], ["hump", 70, -20, "z"], ["hump", 70, -62, "z"],   # residential side streets
	["hump", -40, -20, "z"], ["hump", -40, -66, "z"],                                                      # west lane
	["table", 30, -100, "x"], ["table", 52, -100, "x"],                                                    # avenue 2 in front of the school (x 22..50)
	["table", 0, -20, "z"], ["table", 0, -60, "z"],                                                        # main street
	["rumble", -30, -38.75, "x"], ["rumble", 30, -38.75, "x"], ["rumble", 0, -15, "z"], ["rumble", 0, -75, "z"],
	["cushion", 40, -60, "z"], ["cushion", -60, -100, "x"],
]
const VMAX := {"hump": 4.0, "table": 6.0, "rumble": 9.0, "cushion": 6.0}
const HALF_W := 6.5
static var instance: Node3D = null
var _st := SurfaceTool.new()   # every bump goes into one mesh: 16 bumps as 16 draws was the biggest single cost at the alley spots
var bumps: Array = []   # {type, xf (local x = across the road, local z = along it), len}

func _ready() -> void:
	instance = self
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in PLACES: add_bump(p[0], float(p[1]), float(p[2]), p[3])
	var mi := MeshInstance3D.new(); mi.name = "Bumps"; mi.mesh = _st.commit()
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.9; mi.material_override = m
	add_child(mi)

static func _len(t: String) -> float:
	return {"hump": 3.6, "table": 9.0, "rumble": 4.2, "cushion": 3.6}[t]

# height of one type at (lateral u, along s); 0 outside
static func height(t: String, u: float, s: float) -> float:
	var a := absf(s); var au := absf(u)
	match t:
		"hump":
			var L := 1.8
			return 0.10 * (0.5 + 0.5 * cos(PI * a / L)) if a < L else 0.0
		"table":
			if a < 3.0: return 0.09
			if a < 4.5: return 0.09 * (1.0 - (a - 3.0) / 1.5)
			return 0.0
		"rumble":
			if a > 2.1: return 0.0
			return 0.025 if int(floor((s + 2.1) / 0.6)) % 2 == 0 else 0.0
		"cushion":
			if a > 1.8: return 0.0
			var inpad: bool = (au > 1.15 and au < 2.75) or (au > 3.75 and au < 5.35)
			return 0.08 * (0.5 + 0.5 * cos(PI * a / 1.8)) if inpad else 0.0
	return 0.0

func add_bump(t: String, x: float, z: float, axis: String) -> void:
	var yaw := 0.0 if axis == "z" else PI * 0.5
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.05, z))   # asphalt is drawn at y 0.05 (district.gd)
	bumps.append({"type": t, "xf": xf, "inv": xf.affine_inverse(), "len": _len(t)})
	var root := Node3D.new(); root.transform = xf; root.name = "Bump_" + t; add_child(root)
	var st := _st
	var us: Array = []   # lateral spans to draw: [u0, u1]
	match t:
		"cushion": us = [[1.15, 2.75], [-2.75, -1.15], [3.75, 5.35], [-5.35, -3.75]]
		_: us = [[-HALF_W + 0.2, HALF_W - 0.2]]
	var pts: Array = []   # collider points
	for sp in us:
		var u0: float = sp[0]; var u1: float = sp[1]
		var L: float = _len(t) * 0.5 + (0.0 if t == "rumble" else 0.0)
		var n := 36 if t != "rumble" else 70
		for i in n:
			var s0 := -L + 2.0 * L * i / n; var s1 := -L + 2.0 * L * (i + 1) / n; var sm := (s0 + s1) * 0.5
			var h0 := height(t, (u0 + u1) * 0.5, s0 + 0.0001); var h1 := height(t, (u0 + u1) * 0.5, s1 - 0.0001); var hm := height(t, (u0 + u1) * 0.5, sm)
			if t == "rumble":
				if hm <= 0.0: continue
				h0 = hm; h1 = hm
			var col: Color
			match t:
				"hump": col = YEL if int(floor((sm + 1.8) / 0.45)) % 2 == 0 else INK
				"table": col = WHT if (absf(sm) > 3.0 and int(floor(absf(sm) / 0.5)) % 2 == 0) else BRICK
				"rumble": col = WHT
				_: col = YEL if int(floor((sm + 1.8) / 0.45)) % 2 == 0 else INK
			if h0 <= 0.0 and h1 <= 0.0 and hm <= 0.0: continue
			var A := Vector3(u0, h0 + 0.004, s0); var B := Vector3(u1, h0 + 0.004, s0); var C := Vector3(u1, h1 + 0.004, s1); var D := Vector3(u0, h1 + 0.004, s1)
			for v in [A, B, C, A, C, D]: st.set_color(col); st.set_normal(xf.basis * Vector3.UP); st.add_vertex(xf * v)
			if t == "rumble": pts.append_array([Vector3(u0, 0, s0), Vector3(u1, 0, s0), Vector3(u0, hm, s0), Vector3(u1, hm, s0), Vector3(u0, hm, s1), Vector3(u1, hm, s1)])
		if t != "rumble":
			var ph: Array = []
			var n2 := 18
			for i in n2 + 1:
				var s := -_len(t) * 0.5 + _len(t) * i / n2
				var h := height(t, (u0 + u1) * 0.5, s)
				ph.append(Vector3(u0, h, s)); ph.append(Vector3(u1, h, s)); ph.append(Vector3(u0, 0, s)); ph.append(Vector3(u1, 0, s))
			var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := ConvexPolygonShape3D.new(); sh.points = PackedVector3Array(ph); cs.shape = sh; sb.add_child(cs); root.add_child(sb)
	if t == "rumble":
		var sb2 := StaticBody3D.new(); var cs2 := CollisionShape3D.new(); var sh2 := ConvexPolygonShape3D.new()
		sh2.points = PackedVector3Array([Vector3(-HALF_W + 0.2, 0, -2.1), Vector3(HALF_W - 0.2, 0, -2.1), Vector3(-HALF_W + 0.2, 0.025, -2.1), Vector3(HALF_W - 0.2, 0.025, 2.1), Vector3(-HALF_W + 0.2, 0.025, 2.1), Vector3(HALF_W - 0.2, 0, 2.1)])
		cs2.shape = sh2; sb2.add_child(cs2); root.add_child(sb2)


# Vehicle effect: returns the new speed; rides the vehicle up the profile. Call after the vehicle has moved. wheel = half track (m). The ground y of the vehicle is 'base_y'.
# Height of whatever bump is under a world point, 0 when it is plain road. Used by the bus body to lean and pitch the
# way the road under its wheels actually rises, instead of shaking on a timer.
func height_at_world(p: Vector3) -> float:
	for b in bumps:
		var l: Vector3 = b.inv * p
		var half: float = b.len * 0.5
		if absf(l.x) > HALF_W or absf(l.z) > half: continue
		var h := height(str(b.type), l.x, l.z)
		if h > 0.0001: return h
	return 0.0

func vehicle_step(n: Node3D, speed: float, dt: float, base_y: float, wheel := 0.8) -> float:
	var p := n.global_position
	var best_h := 0.0; var vmax := 1e9; var inside := false
	for b in bumps:
		var l: Vector3 = b.inv * p
		var half: float = b.len * 0.5
		if absf(l.x) > HALF_W or absf(l.z) > half + 6.0: continue
		var t: String = b.type
		if absf(l.z) < half + (5.0 if t != "rumble" else 8.0): vmax = minf(vmax, float(VMAX[t])); inside = true
		var f := n.global_transform.basis * Vector3(0, 0, -1)
		var lat: Vector3 = (b.inv.basis * n.global_transform.basis) * Vector3(1, 0, 0)   # the vehicle's right axis in bump space
		var h := 0.5 * (height(t, l.x + lat.x * wheel, l.z + lat.z * wheel) + height(t, l.x - lat.x * wheel, l.z - lat.z * wheel))
		best_h = maxf(best_h, h)
	if inside and absf(speed) > vmax: speed = move_toward(speed, signf(speed) * vmax, 16.0 * dt)
	var gp := n.global_position; gp.y = lerpf(gp.y, base_y + best_h, clampf(dt * 30.0, 0.0, 1.0)); n.global_position = gp
	return speed
