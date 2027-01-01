extends Node3D
# Builds one district: roads/sidewalks/lights from data/district.json, lots from data/map_v4.json (Hotaru's master map v4).
# so roads, sidewalks and markings are 3 draw calls total no matter how many roads there are.
const DATA := "res://data/district.json"  # roads, sidewalk widths, traffic lights; lots come from map_v4.json
var data: Dictionary

func build() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_ground()
	_roads()
	_lots()
	_traffic_lights()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	return m

func _quad(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var a := Vector3(x0, y, z0); var b := Vector3(x1, y, z0); var c := Vector3(x1, y, z1); var d := Vector3(x0, y, z1)
	st.set_normal(Vector3.UP)
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)
	# make sure the winding faces up
func _box(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, c := Color.WHITE, side_shade := 0.8) -> void:
	var v := [Vector3(x0,y0,z0), Vector3(x1,y0,z0), Vector3(x1,y0,z1), Vector3(x0,y0,z1), Vector3(x0,y1,z0), Vector3(x1,y1,z0), Vector3(x1,y1,z1), Vector3(x0,y1,z1)]
	var faces := [[0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7], [4,5,6,7]]
	for f in faces:
		var a: Vector3 = v[f[0]]; var b: Vector3 = v[f[1]]; var d: Vector3 = v[f[2]]
		st.set_color(c * (1.0 if f == faces[4] else side_shade))
		st.set_normal((b - a).cross(d - b).normalized())
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[f[k]])


# Openings cut through the sidewalk. The two kiosk shafts are closed: the station structure walls the mouth off
# and there is nothing behind it, so the opening was a visible lie - a stairwell you could see and not enter.
# The stations are being rebuilt for the new route and get a second entrance in their own design, so the mouths
# are filled and the kiosk reads as a closed building. Keep this list for any future real opening.
const WALK_HOLES := []
# Sidewalk strips stop at the lot rectangles of shops, houses, apartments and the school (Hotaru put the Main Street shop fronts at |x| 9.9, inside the 6.9..12.3 sidewalk; the sidewalk used to run under the buildings).
var _lot_rects: Array = []
func _load_lot_rects() -> void:
	_lot_rects = []
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v4.json"))
	for l in map.lots:
		var nm := String(l.name)
		if String(l.kind) == "numbered" or String(l.kind) == "school" or nm.begins_with("house_") or nm.begins_with("lane_house") or nm.begins_with("apartment"):
			_lot_rects.append([float(l.x0), float(l.x1), float(l.z0), float(l.z1)])
# the parts of the rectangle that no lot covers
func _lot_free(xa: float, xb: float, za: float, zb: float) -> Array:
	for h in _lot_rects:
		if h[0] < xb and h[1] > xa and h[2] < zb and h[3] > za:
			var out := []
			if h[2] > za: out.append_array(_lot_free(xa, xb, za, h[2]))
			if h[3] < zb: out.append_array(_lot_free(xa, xb, h[3], zb))
			var mz0: float = maxf(za, h[2]); var mz1: float = minf(zb, h[3])
			if h[0] > xa: out.append_array(_lot_free(xa, h[0], mz0, mz1))
			if h[1] < xb: out.append_array(_lot_free(h[1], xb, mz0, mz1))
			return out
	return [[xa, xb, za, zb]]

# Where a building lot meets the pavement, the paving is dirtier: a narrow darker strip on the pavement side of the
# lot's own edge. Flat quads on the pavement top, so no new material and no new draw call. `b0`/`b1` are the pavement
# band across the road, `s0`/`s1` the segment along it.
func _lot_edge_strips(st: SurfaceTool, along_z: bool, b0: float, b1: float, s0: float, s1: float) -> void:
	var lo := minf(b0, b1); var hi := maxf(b0, b1)
	for h in _lot_rects:
		var e0: float; var e1: float; var g0: float; var g1: float
		if along_z:
			e0 = float(h[0]); e1 = float(h[1]); g0 = maxf(float(h[2]), s0); g1 = minf(float(h[3]), s1)
		else:
			e0 = float(h[2]); e1 = float(h[3]); g0 = maxf(float(h[0]), s0); g1 = minf(float(h[1]), s1)
		if g1 - g0 < 0.2: continue
		# each edge gets the strip on its outside, which is the pavement side
		for e in [[e0, -1.0], [e1, 1.0]]:
			var x: float = float(e[0])
			if x <= lo + 0.05 or x >= hi - 0.05: continue
			var d: float = float(e[1]) * CONTACT_W
			# THE STRIP CARRIES A BAKED OCCLUSION TERM, NOT A CONSTANT. A band of one colour is a painted line and
			# measured 0.07% of pixels twice; the falloff is what reads as contact. Only the band is subdivided, across
			# its width - the paving keeps every vertex it had, so the geometry increase is local to the strip and not a
			# subdivision pass over the street. Occlusion is quadratic in distance from the wall, the shape a wall casts
			# on the ground under it: tight at the contact, gone by CONTACT_W.
			# KNOWN APPROXIMATION, on purpose: the DEPTH of the falloff (GRIME_C at the wall) is a chosen value, not
			# derived from the lot's height or the sun. A 20 m tower and a 14 m house meet the ground the same way here,
			# and the junction is dominated by that meeting rather than by how far the wall goes up. Derive it from lot
			# height the day a frame shows it wrong against a tall tower - then there is a frame to judge it by.
			for i in CONTACT_SEGS:
				var t0: float = float(i) / float(CONTACT_SEGS)
				var t1: float = float(i + 1) / float(CONTACT_SEGS)
				var a: float = x + d * t0
				var b: float = x + d * t1
				var ca: Color = SLAB_C * lerpf(GRIME_C, 1.0, t0 * t0)
				var cb: Color = SLAB_C * lerpf(GRIME_C, 1.0, t1 * t1)
				if along_z: _quad_2c(st, minf(a, b), maxf(a, b), g0, g1, 0.3565, ca, cb, true)
				else: _quad_2c(st, g0, g1, minf(a, b), maxf(a, b), 0.3565, ca, cb, false)

func _walk_cut(st: SurfaceTool, xa: float, xb: float, za: float, zb: float) -> void:
	for h in WALK_HOLES:
		if h[0] < xb and h[1] > xa and h[2] < zb and h[3] > za:
			if h[2] > za: _walk_cut(st, xa, xb, za, h[2])
			if h[3] < zb: _walk_cut(st, xa, xb, h[3], zb)
			var mz0: float = maxf(za, h[2]); var mz1: float = minf(zb, h[3])
			if h[0] > xa: _walk_cut(st, xa, h[0], mz0, mz1)
			if h[1] < xb: _walk_cut(st, h[1], xb, mz0, mz1)
			return
	_walk_slab(st, xa, xb, za, zb)
	_walk_body(xa, xb, za, zb)


# Paving joints. A pavement reads as paving because of the lines between the slabs, so the top face is a darker
# bed with slabs set 2 cm apart on top of it: one mesh, one material, one draw, no extra cost per slab. The slab
# size is deliberately coarse (1.8 x 0.9 m) so the joints read at street distance instead of turning to noise.
const SLAB_W := 1.8
const SLAB_L := 0.9
const JOINT_C := Color(0.62, 0.60, 0.57)
const SLAB_C := Color(0.80, 0.76, 0.72)
const SLAB_VAR := 0.05        # how much a slab's own corners differ from each other, fraction of its colour
const CONTACT_W := 0.55       # how far out from a wall the ground is still visibly darkened
const CONTACT_SEGS := 5       # segments across the contact band: the only vertices this change adds
const GRIME_C := 0.50         # the strip where a building lot meets the paving: the same stone, dirty
const GRATE_C := Color(0.20, 0.20, 0.22)   # cast-iron drain grate, darker than the asphalt so it reads as a hole
const KERB_C := Color(0.72, 0.70, 0.68)
const KERB_DIRT := Color(0.34, 0.31, 0.28)
const ASPHALT_DIRT := Color(0.21, 0.21, 0.23)

# A stable value in -1..1 for a world position. Not smooth noise and not meant to be: it is read once per corner, and
# what matters is that the same corner always gets the same value.
func _noise2(x: float, z: float) -> float:
	var h: float = sin(x * 12.9898 + z * 78.233) * 43758.5453
	return (h - floor(h)) * 2.0 - 1.0

# One slab whose four corners carry slightly different tones, so no slab is a flat colour. The quad keeps its two
# triangles, so this adds no geometry at all: it only uses the per-vertex colour the pavement material already reads.
func _quad_grad(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y: float, base: Color, amp: float) -> void:
	var p := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	st.set_normal(Vector3.UP)
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(base * (1.0 + amp * _noise2(p[k].x, p[k].z)))
		st.add_vertex(p[k])
const SOIL_C := Color(0.42, 0.36, 0.30)   # planting strip along the outer pavement edge, so grass meets a border

# A quad whose two rows carry different vertex colours, so the colour ramps across it. `across_x` says which axis the
# ramp runs along; the row at the low end of that axis gets `c_lo`.
func _quad_2c(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y: float, c_lo: Color, c_hi: Color, across_x: bool) -> void:
	var p := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	var cc := [c_lo, c_hi, c_hi, c_lo] if across_x else [c_lo, c_lo, c_hi, c_hi]
	st.set_normal(Vector3.UP)
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(cc[k])
		st.add_vertex(p[k])

func _quad_c(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y: float, c: Color) -> void:
	var a := Vector3(x0, y, z0); var b := Vector3(x1, y, z0); var c2 := Vector3(x1, y, z1); var d := Vector3(x0, y, z1)
	st.set_normal(Vector3.UP)
	st.set_color(c)
	for v in [a, b, c2, a, c2, d]:
		st.add_vertex(v)

func _walk_slab(st: SurfaceTool, xa: float, xb: float, za: float, zb: float) -> void:
	var base := Color(0.80, 0.76, 0.72)
	_box(st, xa, xb, za, zb, 0.0, 0.34, base)
	_box(st, xa, xb, za, zb, 0.34, 0.35, JOINT_C)
	var nx: int = maxi(1, int(ceil((xb - xa) / SLAB_W)))
	var nz: int = maxi(1, int(ceil((zb - za) / SLAB_L)))
	var w: float = (xb - xa) / float(nx)
	var l: float = (zb - za) / float(nz)
	for i in nx:
		for j in nz:
			# A hand-laid pavement does not line up: each slab is inset by its own 12-26 mm instead of a fixed 20, so
			# the joint between two slabs runs 24-52 mm instead of being the same width everywhere.
			var ji: float = 0.012 + 0.014 * (0.5 + 0.5 * _noise2(float(i) * 3.7 + xa, float(j) * 5.1 + za))
			var x0: float = xa + i * w + ji
			var x1: float = xa + (i + 1) * w - ji
			var z0: float = za + j * l + ji
			var z1: float = za + (j + 1) * l - ji
			if x1 <= x0 or z1 <= z0: continue
			var v: float = 0.94 + 0.08 * absf(sin(float(i) * 12.9898 + float(j) * 78.233))
			_quad_grad(st, x0, x1, z0, z1, 0.355, base * v, SLAB_VAR)

func _mesh_from(st: SurfaceTool, c: Color, nm: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = st.commit()
	mi.material_override = _mat(c)
	if nm == "Ground":
		# THE GROUND READS AS A COLOUR, NOT A SURFACE. A flat, fully saturated mint fill covering most of the frame is
		# what makes an otherwise fine street look like a children's game. No texture file and no new asset: two
		# octaves of value noise in the fragment shader break the fill up, and the base is pulled off green toward a
		# worn earth tone. Cost is two sin-hash lookups per pixel on one large mesh, measured with the rest of the pass.
		var gs := ShaderMaterial.new()
		gs.shader = Shader.new()
		gs.shader.code = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 base_col : source_color = vec3(0.33, 0.32, 0.29);
varying vec3 wpos;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	float a = h21(i); float b = h21(i + vec2(1.0, 0.0));
	float c = h21(i + vec2(0.0, 1.0)); float d = h21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = vn(wpos.xz * 0.35) * 0.62 + vn(wpos.xz * 1.90) * 0.38;
	ALBEDO = base_col * (0.80 + 0.40 * n);
	ROUGHNESS = 1.0;
}
"""
		mi.material_override = gs
	if nm == "Sidewalks":
		var vm := StandardMaterial3D.new(); vm.vertex_color_use_as_albedo = true; vm.roughness = 1.0
		vm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		mi.material_override = vm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _ground() -> void:
	# core ground: one slab, split into rectangles around the rail corridor hole (data/rail_b2.json)
	var rects: Array = preload("res://world/rail.gd").slab_rects([-140.0, 250.0, -186.0, 40.0])
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new(); body.name = "GroundBody"; add_child(body)
	for r in rects:
		_quad(st, r[0], r[1], r[2], r[3], -0.02)
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(r[1] - r[0], 1, r[3] - r[2])
		cs.shape = bs; cs.position = Vector3((r[0] + r[1]) / 2.0, -0.5, (r[2] + r[3]) / 2.0); body.add_child(cs)
	_mesh_from(st, Color(0.45, 0.60, 0.40), "Ground")
	_cut_walls()

# The open rail cut leaves a 5.8 m hole in the ground slab with nothing along its edge, so walking off the street
# there dropped the player 4.5 m onto the track bed (measured at z 50, 60, 120 and 135). An invisible wall on
# each side of the cut keeps him on the street. The platform hall and the stair mouths are not touched: those are
# the ways down, and they are wider than 5.8 m.
func _cut_walls() -> void:
	var rj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_south.json"))
	var body := StaticBody3D.new(); body.name = "CutWalls"; add_child(body)
	for h in rj.get("holes", []):
		var w: float = float(h[1]) - float(h[0])
		if absf(w - 5.8) > 0.05: continue
		var z0: float = float(h[2]); var z1: float = float(h[3])
		for x in [float(h[0]), float(h[1])]:
			var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
			bs.size = Vector3(0.2, 7.0, z1 - z0); cs.shape = bs
			cs.position = Vector3(x, -2.5, (z0 + z1) * 0.5)
			body.add_child(cs)

# interval helpers: a road covers [at-w/2, at+w/2] across and [from,to] along
func _span(r: Dictionary) -> Vector2:
	return Vector2(minf(r.from, r.to), maxf(r.from, r.to))

func _cut(lo: float, hi: float, holes: Array) -> Array:
	var segs := [Vector2(lo, hi)]
	for h in holes:
		var nxt := []
		for s in segs:
			if h.y <= s.x or h.x >= s.y:
				nxt.append(s)
			else:
				if h.x > s.x: nxt.append(Vector2(s.x, h.x))
				if h.y < s.y: nxt.append(Vector2(h.y, s.y))
		segs = nxt
	return segs

func _roads() -> void:
	var rw: float = data.road_width
	var sw: float = data.sidewalk_width
	var asphalt := SurfaceTool.new(); asphalt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walk := SurfaceTool.new(); walk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := SurfaceTool.new(); paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roads: Array = data.roads
	_load_lot_rects()
	for r in roads:
		var sp := _span(r)
		var segs := [sp]
		if r.has("gap"):
			segs = _cut(sp.x, sp.y, [Vector2(r.gap[0], r.gap[1])])
		for s in segs:
			if r.axis == "z":
				_quad(asphalt, r.at - rw / 2, r.at + rw / 2, s.x, s.y, 0.05)
			else:
				_quad(asphalt, s.x, s.y, r.at - rw / 2, r.at + rw / 2, 0.05)
	# sidewalks: both sides of every road, with holes where another road crosses
	for r in roads:
		var sp := _span(r)
		var holes := []
		for o in roads:
			if o == r or o.axis == r.axis: continue
			var osp := _span(o)
			if r.at >= osp.x - rw / 2 and r.at <= osp.y + rw / 2 and sp.x <= o.at + rw / 2 and sp.y >= o.at - rw / 2:
				holes.append(Vector2(o.at - rw / 2, o.at + rw / 2))
		var segs := _cut(sp.x, sp.y, holes)
		for s in segs:
			if s.y - s.x < 0.5: continue
			for side in [-1.0, 1.0]:
				# Hotaru v3: sidewalk 5.4 m wide, 6.9 to 12.3 m off the centre line, 0.35 m high, with a 0.4 m curb strip at 6.9 m
				var a0: float = r.at + side * 6.9
				var a1: float = r.at + side * 12.3
				# kerb runs from the asphalt edge (6.5) to 7.3, so no bare ground is left between road and pavement,
				# and stands 2 cm proud of the 0.35 m walking surface instead of 15 cm
				var c0: float = r.at + side * 6.5
				var c1: float = r.at + side * 7.3
				if r.axis == "z":
					for fr in _lot_free(minf(a0, a1), maxf(a0, a1), s.x, s.y):
						if fr[1] - fr[0] > 0.05 and fr[3] - fr[2] > 0.05: _walk_cut(walk, fr[0], fr[1], fr[2], fr[3])
					_lot_edge_strips(walk, true, a0, a1, s.x, s.y)
					_box(walk, minf(c0, c1), maxf(c0, c1), s.x, s.y, 0.0, 0.37, KERB_C)
					# the lip: 2 cm of stand-proud is invisible at eye height on its own, so the kerb's top edge carries
					# a worn darker band, and the asphalt side gets a grime line and a dirt plinth at the bottom
					var ke: float = r.at + side * 6.5
					_quad_c(walk, minf(ke, ke + side * 0.09), maxf(ke, ke + side * 0.09), s.x, s.y, 0.371, KERB_C * 0.80)
					_quad_c(walk, minf(ke - side * 0.16, ke), maxf(ke - side * 0.16, ke), s.x, s.y, 0.056, ASPHALT_DIRT)
					_box(walk, minf(ke - side * 0.02, ke + side * 0.10), maxf(ke - side * 0.02, ke + side * 0.10), s.x, s.y, 0.0, 0.13, KERB_DIRT)
					for fr in _lot_free(minf(a1 - 0.35, a1), maxf(a1 - 0.35, a1), s.x, s.y):
						if fr[1] - fr[0] > 0.05 and fr[3] - fr[2] > 0.05: _box(walk, fr[0], fr[1], fr[2], fr[3], 0.0, 0.42, SOIL_C)
					_quad(paint, r.at + side * 6.0 - 0.07, r.at + side * 6.0 + 0.07, s.x, s.y, 0.08)
				else:
					for fr in _lot_free(s.x, s.y, minf(a0, a1), maxf(a0, a1)):
						if fr[1] - fr[0] > 0.05 and fr[3] - fr[2] > 0.05:
							_walk_slab(walk, fr[0], fr[1], fr[2], fr[3])
							_walk_body(fr[0], fr[1], fr[2], fr[3])
					_lot_edge_strips(walk, false, a0, a1, s.x, s.y)
					_box(walk, s.x, s.y, minf(c0, c1), maxf(c0, c1), 0.0, 0.37, KERB_C)
					var kz: float = r.at + side * 6.5
					_quad_c(walk, s.x, s.y, minf(kz, kz + side * 0.09), maxf(kz, kz + side * 0.09), 0.371, KERB_C * 0.80)
					_quad_c(walk, s.x, s.y, minf(kz - side * 0.16, kz), maxf(kz - side * 0.16, kz), 0.056, ASPHALT_DIRT)
					_box(walk, s.x, s.y, minf(kz - side * 0.02, kz + side * 0.10), maxf(kz - side * 0.02, kz + side * 0.10), 0.0, 0.13, KERB_DIRT)
					for fr in _lot_free(s.x, s.y, minf(a1 - 0.35, a1), maxf(a1 - 0.35, a1)):
						if fr[1] - fr[0] > 0.05 and fr[3] - fr[2] > 0.05: _box(walk, fr[0], fr[1], fr[2], fr[3], 0.0, 0.42, SOIL_C)
					_quad(paint, s.x, s.y, r.at + side * 6.0 - 0.07, r.at + side * 6.0 + 0.07, 0.08)
		# dashed centre line, skipped inside junctions
		var run := _cut(sp.x, sp.y, holes)
		for s in run:
			var p: float = s.x + 1.0
			while p + 2.0 < s.y:
				if r.axis == "z":
					_quad(paint, r.at - 0.1, r.at + 0.1, p, p + 2.0, 0.08)
				else:
					_quad(paint, p, p + 2.0, r.at - 0.1, r.at + 0.1, 0.08)
				p += 5.0
			# LANE LINE each side of the centre: 3 m dash, 6 m gap, at 3.2 m off the centre. Only on the roads wide enough
			# to hold two lanes a side; on the 8-9 m streets the second line would run under the kerb lane's wheels.
			if rw >= 11.0:
				for side in [-1.0, 1.0]:
					var lx: float = r.at + side * 3.2
					var q: float = s.x + 3.0
					while q + 3.0 < s.y:
						if r.axis == "z":
							_quad(paint, lx - 0.075, lx + 0.075, q, q + 3.0, 0.08)
						else:
							_quad(paint, q, q + 3.0, lx - 0.075, lx + 0.075, 0.08)
						q += 9.0
			# IRONWORK, into the sidewalk mesh: it already carries per-vertex colour, so the paint mesh stays one colour and
			# no draw call is added. A drain grate against the kerb every 14 m. No square manhole plates: the town already
			# carries round covers from its own decal pass, and a second, worse lid beside them read as a modelling error.
			var g: float = s.x + 7.0
			while g < s.y:
				for side in [-1.0, 1.0]:
					var gx: float = r.at + side * 6.1
					if r.axis == "z":
						_quad_c(walk, gx - 0.28, gx + 0.28, g - 0.65, g + 0.65, 0.076, GRATE_C)
					else:
						_quad_c(walk, g - 0.65, g + 0.65, gx - 0.28, gx + 0.28, 0.076, GRATE_C)
				g += 14.0
	# plain zebra stripes (placeholder marking, not a Hotaru design) on N-S roads just outside each E-W road
	for r in roads:
		if r.axis != "z": continue
		var sp2 := _span(r)
		for o in roads:
			if o.axis != "x": continue
			var osp := _span(o)
			if r.at < osp.x or r.at > osp.y: continue
			if o.has("gap") and r.at > o.gap[0] and r.at < o.gap[1]: continue
			if o.at < sp2.x + 4.0 or o.at > sp2.y - 4.0: continue
			for side in [-1.0, 1.0]:
				var zc: float = o.at + side * (rw / 2 + 2.0)
				# 0.45 m bars with a 0.45 m gap, full carriageway width: the Japanese crossing bar, not the wide placeholder stripe
				var k := -6.0
				while k <= 6.0:
					_quad(paint, r.at + k - 0.225, r.at + k + 0.225, zc - 1.5, zc + 1.5, 0.08)
					k += 0.9
				# STOP BAR on the approaching half only, 2.4 m back from the crossing. Left-hand traffic, so the lane that
				# stops is the left-hand one for its direction of travel: -x when heading -z, +x when heading +z.
				var sx0: float = r.at - 6.0
				var sx1: float = r.at - 0.3
				if side < 0.0:
					sx0 = r.at + 0.3; sx1 = r.at + 6.0
				var zb: float = zc - side * 3.55
				_quad(paint, sx0, sx1, zb - 0.225, zb + 0.225, 0.08)
	# THE EAST TOWN LANE. The town already runs past the end of the road at x = 240: the far field's ground continues at y 0, the
	# houses are solid, and the shipping player walks from the district into et_house_4_int through the clear band at z -99..-93
	# (tests/_eastdoor.gd). What was missing was a street to look at, which is why the todo and everyone reading it believed the
	# town stopped. Drawn here in the town's own materials and its own tools, so it costs no new asset and no extra draw call.
	#
	# IT IS DRAWN FLAT ON PURPOSE. There is no collision under this lane but the far field's ground at y 0, so a raised pavement
	# would be a 35 cm step the body walks through. The carriageway sits at 0.05, the pavement at 0.07 and the kerb is a 12 cm
	# lip the body steps over, which reads as a street from eye height and cannot trip anyone. A raised pavement needs its own
	# collider and is the next pass, not this one.
	# IT STARTS WHERE THE TOWN'S OWN ASPHALT ENDS. The district's asphalt runs x -112..240 and the lane started at 244, so four metres
	# of plain ground sat between them with the player standing on it - which is what the hard edge in the frame was. 240 is the
	# join, and both are at y 0.05.
	var ex0 := 240.0; var ex1 := 282.0
	# THE CARRIAGEWAY IS ITS OWN MESH SO IT CAN BE ITS OWN COLOUR. The town's asphalt is a blue-grey (0.30, 0.31, 0.36) which
	# reads as lavender on a small street under a blue sky; a residential lane is a dark neutral. One extra draw call for the
	# whole lane, which is the price of the colour being right.
	var asphalt_e := SurfaceTool.new(); asphalt_e.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(asphalt_e, ex0, ex1, -97.5, -94.5, 0.05)
	# THE GUTTER AT THE SEAM. The district's ground ends in its own soft edge and the new asphalt starts at x=244, and a hard
	# join between two floors read as two floors. A cast-iron grate across the mouth of the lane is what a street has where the
	# surface changes, and it costs one quad.
	_quad_c(walk, 239.90, 239.98, -97.5, -94.5, 0.052, Color(0.15, 0.15, 0.16))
	# THE PAVEMENT IS MID CONCRETE, NOT SLAB WHITE. SLAB_C is the town's kerbstone colour and at 1.5 m wide either side of a
	# 3 m carriageway it made the two strips the brightest thing in the frame - a pavement in a residential street is not
	# brighter than the road. Measured on the frame before this change: pavement (78,87,102) against road (68,70,77). The kerb
	# stays a shade lighter than the pavement so it reads as the line, and is no longer the lightest thing on the ground.
	const EAST_PAVE := Color(0.42, 0.41, 0.39)
	const EAST_KERB := Color(0.52, 0.50, 0.47)
	_box(walk, ex0, ex1, -99.0, -97.5, 0.0, 0.07, EAST_PAVE)
	_box(walk, ex0, ex1, -94.5, -93.0, 0.0, 0.07, EAST_PAVE)
	# the kerb: 18 cm of stone, not a painted stripe, with its road side left in shadow by the box's own side shading
	_box(walk, ex0, ex1, -97.68, -97.5, 0.0, 0.18, EAST_KERB)
	_box(walk, ex0, ex1, -94.5, -94.32, 0.0, 0.18, EAST_KERB)
	_mesh_from(asphalt_e, Color(0.19, 0.19, 0.20), "EastAsphalt")
	_mesh_from(asphalt, Color(0.30, 0.31, 0.36), "Asphalt")
	_mesh_from(walk, Color.WHITE, "Sidewalks")
	_mesh_from(paint, Color(0.95, 0.93, 0.85), "Markings")

var _stair_hole: Array = []
# Every opening the sidewalk mesh cuts has to be cut from its collider too, or you see a stairwell and walk on
# invisible floor over it. WALK_HOLES are the two kiosk mouths; the rail stair opening comes from rail_b2.json.
func _walk_body(x0: float, x1: float, z0: float, z1: float) -> void:
	if _stair_hole.is_empty(): _stair_hole = JSON.parse_string(FileAccess.get_file_as_string("res://data/rail_b2.json")).stair.hole   # parsed once, not once per sidewalk fragment
	var holes: Array = WALK_HOLES.duplicate()
	holes.append(_stair_hole)
	_walk_body_holes(x0, x1, z0, z1, holes)

func _walk_body_holes(x0: float, x1: float, z0: float, z1: float, holes: Array) -> void:
	for h in holes:
		if not (float(h[1]) > x0 and float(h[0]) < x1 and float(h[3]) > z0 and float(h[2]) < z1): continue
		if float(h[2]) > z0: _walk_body_holes(x0, x1, z0, float(h[2]), holes)
		if float(h[3]) < z1: _walk_body_holes(x0, x1, float(h[3]), z1, holes)
		var zz0: float = maxf(z0, float(h[2])); var zz1: float = minf(z1, float(h[3]))
		if float(h[0]) > x0: _walk_body_holes(x0, float(h[0]), zz0, zz1, holes)
		if float(h[1]) < x1: _walk_body_holes(float(h[1]), x1, zz0, zz1, holes)
		return
	_walk_body_box(x0, x1, z0, z1)

func _walk_body_box(x0: float, x1: float, z0: float, z1: float) -> void:
	var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(x1 - x0, 0.35, z1 - z0); cs.shape = bs; body.add_child(cs)
	add_child(body); body.position = Vector3((x0 + x1) / 2.0, 0.175, (z0 + z1) / 2.0)

# How many of the lot's wall triangles a horizontal ray along +z crosses. One crossing means the wall is open at that
# height (the ray passes through the doorway and hits only the back wall); two or more means the wall is solid there.
func _ray_crossings(tri: PackedVector3Array, o: Vector3, dir := Vector3(0, 0, 1)) -> int:
	var n := 0
	var k := 0
	while k + 2 < tri.size():
		if Geometry3D.ray_intersects_triangle(o, dir, tri[k], tri[k + 1], tri[k + 2]) != null: n += 1
		k += 3
	return n

# THE DOOR OFFSET LIVES IN THE MODEL'S OWN SPACE, so it has to turn with the lot. Every lot with rot 0
# answered the doorway measurement and every lot with rot 90 failed it - measured from a start 1.60 m in
# front of the assumed plane, the wall stands 0.05 m past that plane on a rot-0 lot and 0.35, 0.75 and
# 1.15 m past it on the three rot-90 lots, i.e. the assumed plane was inside the building.
func _et_door_world(l: Dictionary, dd: Dictionary, rot_deg: float) -> Dictionary:
	var yaw: float = deg_to_rad(rot_deg)
	var b := Basis(Vector3.UP, yaw)
	var off := Vector3(float(dd.get("x", 0.0)), 0.0, float(dd.get("z", -4.15)))
	var p := Vector3(float(l.cx), 0.0, float(l.cz)) + b * off
	var outward := b * Vector3(0.0, 0.0, -1.0)
	return {"p": p, "dir": outward, "basis": b}

func _lots() -> void:
	var holder := Node3D.new(); holder.name = "Lots"; add_child(holder)
	# THE LOTS THAT ARE BUILT IN PLACE. One for now (world/shells.gd SEAMLESS_LOTS): a lot named there gets its own walls
	# in collision and a solid leaf, instead of the box that stands in for the whole building.
	var sl: Dictionary = load("res://world/shells.gd").SEAMLESS_LOTS
	var sh: Node = load("res://world/shells.gd").new()   # for the tower's own doorway measurement; freed at the end of this pass
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_v4.json"))
	var cells := {}  # 40 m grid cell -> SurfaceTool, so far chunks can be culled by distance
	# THE MERGED CELL KEEPS EACH SOURCE SURFACE'S CULL MODE. One override with the default CULL_BACK replaced every
	# source material's mode, so a double-sided wall vanished when seen from inside and a tower interior showed the
	# street. Three passes, one per mode the engine has: back (the default, and where massing boxes go), disabled, and
	# front - front is handled explicitly rather than falling through, because "not disabled" is not "back cull".
	var cells_ds := {}
	var cells_front := {}
	var nblocks := 0
	var classes := [11.0, 14.0, 17.0, 20.0, 23.0]
	# Hotaru towers G1-G41 v1.2 placement (data/towers_g.json): 17/20/23 m lots get the tower GLB, 11/14 m lots keep the massing box at that class height until those models land
	var tg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/towers_g.json"))
	var placed := []
	var ci := 0
	for l in map.lots:
		if l.kind == "generated" and tg.has(l.id):
			var an: String = tg[l.id].asset
			var hcls := float(an.get_slice("m", 0).get_slice("_", 2)) if an.contains("m") else 11.0
			l["height"] = hcls
			var tp := "res://assets/models/towers/%s.glb" % an
			if ResourceLoader.exists(tp):
				# bake the tower mesh (vertex colour, one material) into the 40 m cell mesh: same draw as the blocks, 0 extra draws
				var ti: Node3D = load(tp).instantiate()
				if ti == null:
					print("DISTRICT lot %s: %s did not instantiate, no leaf and no walls for it" % [String(l.id), tp])
					continue
				var ck2 := Vector2i(int(floor(l.cx / 40.0)), int(floor(l.cz / 40.0)))
				if not cells.has(ck2):
					var nst2 := SurfaceTool.new(); nst2.begin(Mesh.PRIMITIVE_TRIANGLES); cells[ck2] = nst2
				var tx := Transform3D(Basis(Vector3.UP, deg_to_rad(float(tg[l.id].rot))), Vector3(l.cx, 0, l.cz))
				var leaf_mesh: Mesh = null
				var leaf_xf := Transform3D.IDENTITY
				var leaf_travel_m := 0.0
				var in_place: bool = sl.has(String(l.id))
				var e_door_x: float = 0.0
				if in_place:
					e_door_x = float(sh._tower_door(tp).get("x", 0.0))
				var tri := PackedVector3Array()      # world-space triangles, walls only, for the lot's own collision
				var inner_front := -1e9              # the front wall's inner face, for placing the room behind it
				for mi2 in ti.find_children("*", "MeshInstance3D", true, false):
					# THE LEAF IS NOT BAKED. It has to travel, so it stays a node of its own per lot and everything else merges.
					if _is_door_leaf((mi2 as MeshInstance3D).get_aabb().size):
						leaf_mesh = (mi2 as MeshInstance3D).mesh
						leaf_xf = (mi2 as MeshInstance3D).transform
						leaf_travel_m = float((mi2 as MeshInstance3D).get_meta("slide_travel", 0.0))
						continue
					var arr: Array = (mi2 as MeshInstance3D).mesh.surface_get_arrays(0)
					var smat: Material = (mi2 as MeshInstance3D).mesh.surface_get_material(0)
					var cmode := int(BaseMaterial3D.CULL_BACK)
					if smat is BaseMaterial3D: cmode = int((smat as BaseMaterial3D).cull_mode)
					var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
					var cs2: PackedColorArray = arr[Mesh.ARRAY_COLOR]; var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
					var target: SurfaceTool
					match cmode:
						int(BaseMaterial3D.CULL_DISABLED):
							if not cells_ds.has(ck2):
								var nst7 := SurfaceTool.new(); nst7.begin(Mesh.PRIMITIVE_TRIANGLES); cells_ds[ck2] = nst7
							target = cells_ds[ck2]
						int(BaseMaterial3D.CULL_FRONT):
							if not cells_front.has(ck2):
								var nst8 := SurfaceTool.new(); nst8.begin(Mesh.PRIMITIVE_TRIANGLES); cells_front[ck2] = nst8
							target = cells_front[ck2]
						_:
							if not cells.has(ck2):
								var nst9 := SurfaceTool.new(); nst9.begin(Mesh.PRIMITIVE_TRIANGLES); cells[ck2] = nst9
							target = cells[ck2]
					for i in ix:
						target.set_color(cs2[i] * 0.8); target.set_normal(tx.basis * ns[i]); target.add_vertex(tx * vs[i])
					if in_place:
						for i in ix: tri.append(tx * vs[i])
						# the front wall's inner face, measured ALONG THE LOT'S OWN FORWARD AXIS. This scan used world z, which
						# is only the lot's forward on a rot-0 lot: on the three rot-90 lots it found nothing and answered the
						# -1e9 sentinel, which then put the room's origin a billion metres away - the room loaded and never
						# cleared, because the exit had no room to leave. Same class as the door offset, same fix: one frame.
						var lyaw: float = deg_to_rad(float(tg[l.id].rot))
						var lfwd: Vector3 = Basis(Vector3.UP, lyaw) * Vector3(0, 0, 1)
						var lcen := Vector3(float(l.cx), 0.0, float(l.cz))
						for v in vs:
							var w: Vector3 = tx * v
							var along: float = (w - lcen).dot(lfwd)
							if along < -3.55 and along > -4.75:
								inner_front = maxf(inner_front, along)
				ti.free()
				if leaf_mesh != null:
					_leaf_node(leaf_mesh, tx * leaf_xf, String(l.id), holder, leaf_travel_m)
					# A SOLID LEAF THAT TRAVELS WITH ITS NODE. The leaf is a node of its own since the door kit, so a trimesh
					# of the tower would leave the doorway permanently open: closed would mean nothing. The body is a child
					# of the leaf, so it moves with the slide.
					if in_place:
						var lnode: MeshInstance3D = leaf_slots[String(l.id)]["node"]
						var ab: AABB = leaf_mesh.get_aabb()
						var lb := StaticBody3D.new(); var lcs := CollisionShape3D.new(); var lbs := BoxShape3D.new()
						lbs.size = ab.size; lcs.shape = lbs; lcs.position = ab.get_center()
						lb.add_child(lcs); lnode.add_child(lb)
						lb.name = "LeafBody_%s" % String(l.id)
						print("SEAMLESS LOT %s: leaf %s now solid, box %.4f x %.4f x %.4f at %s" % [String(l.id), lnode.name, ab.size.x, ab.size.y, ab.size.z, str(ab.get_center())])
				# THE THRESHOLD. The doorway's clear opening starts where the sill's top face is, and the sill is the wall
				# below it: the highest wall vertex inside the door's own span, low down, is that top. Measured, not assumed -
				# tower_g_20m_v1_4 answers 0.50 against a 0.22 m player step, which is why a stoop is needed at all.
				var threshold := 0.0
				if in_place:
					# MEASURED THE WAY THE BODY MEETS IT: a ray along the door axis at the door centre, stepping up in 0.05 m,
					# and the sill is the first height where the wall is open (exactly one crossing - the back wall). The
					# vertex method used here first answered 0.5999 on this tower where the opening actually starts at 0.50,
					# because it took the highest vertex below 1.20 in the door span and caught a rail the ray passes beside.
					# That 0.10 m is the difference between a player who fits under the lintel and one who does not.
					var dw: Dictionary = _et_door_world(l, sh._tower_door(tp), float(tg[l.id].rot))
					var dwp: Vector3 = dw["p"]
					var ddir: Vector3 = dw["dir"]
					var inward: Vector3 = -ddir
					var start: Vector3 = dwp + ddir * 1.20
					for y10 in range(2, 56):
						var y: float = float(y10) * 0.05
						if _ray_crossings(tri, Vector3(start.x, y, start.z), inward) == 1:
							threshold = y
							break
					# THE HEAD, same ray continued upward: the first height where the wall closes again is the lintel. Read
					# the same way the sill is, so the clear height is a measurement of the opening rather than of a vertex.
					var head := 0.0
					if threshold > 0.0:
						var yh: float = threshold + 0.05
						while yh < 3.0:
							if _ray_crossings(tri, Vector3(start.x, yh, start.z), inward) != 1:
								head = yh
								break
							yh += 0.05
					l["_threshold"] = threshold
					l["_head"] = head
					print("SEAMLESS LOT %s: doorway threshold y %.4f, head y %.4f, clear %.4f" % [String(l.id), threshold, head, head - threshold])
				# THE STOOP. A shop floor standing above its pavement is ordinary, and this tower's doorway opens at y 0.50 -
				# more than twice the player's 0.22 step. The steps go in the street, in front of the wall, because the wall
				# below the opening is solid: risers are capped at 0.20 so each is inside the step limit, and the count comes
				# from the measured threshold rather than a fixed number. The top tread meets the wall at the threshold height.
				if in_place and threshold > 0.02:
					var n: int = int(ceil(threshold / 0.20))
					var rise: float = threshold / float(n)
					var tread: float = 0.25
					var dws: Dictionary = _et_door_world(l, sh._tower_door(tp), float(tg[l.id].rot))
					var dwp2: Vector3 = dws["p"]
					var ddir2: Vector3 = dws["dir"]
					var dbasis: Basis = dws["basis"]
					var door_w: float = float(sh._tower_door(tp).get("w", 1.0))
					for i in range(n):
						var top: float = rise * float(n - i)
						var step_p: Vector3 = dwp2 + ddir2 * ((float(i) + 0.5) * tread) + Vector3(0, top * 0.5, 0)
						var mi3 := MeshInstance3D.new()
						var bm := BoxMesh.new(); bm.size = Vector3(door_w, top, tread); mi3.mesh = bm
						mi3.transform = Transform3D(dbasis, step_p)
						holder.add_child(mi3)
						var sb := StaticBody3D.new(); var scs := CollisionShape3D.new(); var sbs := BoxShape3D.new()
						sbs.size = Vector3(door_w, top, tread); scs.shape = sbs; sb.add_child(scs)
						holder.add_child(sb); sb.transform = Transform3D(dbasis, step_p)
					print("SEAMLESS LOT %s: stoop %d risers of %.4f, tread %.2f, run %.2f, door (%.4f,%.4f) outward (%.2f,%.2f)" % [String(l.id), n, rise, tread, float(n) * tread, dwp2.x, dwp2.z, ddir2.x, ddir2.z])
					# THE LOT'S FLOOR, BUILT WITH THE WORLD. The doorway has to be geometry before the player arrives: entry
					# is a crossing of the aperture, not a distance test, so the surface he steps onto cannot be built at
					# the moment he crosses it. Collision only - the room's own visible floor still arrives with the room,
					# and the street view is unchanged because nothing here is drawn. Its front edge is the stoop's top
					# tread inner edge, so the walking surface is continuous from the street to the room at one height.
					# AND IT OVERLAPS THE STOOP BY 0.15, rather than meeting it edge to edge. Measured: when the floor's front
					# edge sits exactly on the wall plane it coincides with the band's top front edge and with the top
					# tread's inner edge, and a capsule arriving there balances on three edges at once and jams with its
					# feet 0.036 below the surface (blocked at z -0.4403 three times out of three). The overlap is at the
					# same height, so there is no step; what it removes is the edge.
					# IN THE LOT'S OWN SPACE, like the door and the stoop above it. This floor used to be laid on the
					# world z axis, which is only correct for a rot-0 lot: on a rot-90 lot it would sit across the
					# building instead of behind its doorway. The front edge is the stoop's inner edge in lot space and
					# the back edge is the lot's own back, so the same 0.15 overlap is kept and the box turns with the lot.
					var dd_l: Dictionary = sh._tower_door(tp)
					var f_front_l: float = float(dd_l.get("z", -4.15)) - 0.15
					var f_back_l: float = float(l.size_z) * 0.5
					var f_depth: float = f_back_l - f_front_l
					if f_depth > 0.5:
						var fb := StaticBody3D.new(); var fcs := CollisionShape3D.new(); var fbs := BoxShape3D.new()
						# 0.05 of margin per side. That is enough for a tower lot and NOT enough for a lined house lot:
						# design's perimeter lining grows a house footprint by 0.0723 on x and 0.0539 on z, so a lined
						# lot taking this path would leave the lining's outer skin 0.022 beyond the floor. Harmless today,
						# because this path only ever runs for tower lots; the day a lined house lot comes through here,
						# raise this margin past the lining thickness rather than discovering it as a gap at the wall.
						fbs.size = Vector3(float(l.size_x) + 0.10, 1.0, f_depth)
						fcs.shape = fbs; fb.add_child(fcs)
						var fbasis: Basis = Basis(Vector3.UP, deg_to_rad(float(tg[l.id].rot)))
						fb.transform = Transform3D(fbasis, Vector3(float(l.cx), 0.0, float(l.cz)) + fbasis * Vector3(float(dd_l.get("x", 0.0)), threshold - 0.5, (f_front_l + f_back_l) * 0.5))
						holder.add_child(fb); fb.name = "EagerFloor_%s" % String(l.id)
						print("SEAMLESS LOT %s: eager floor %.2f wide x %.2f deep (lot space), top y %.4f, front %.4f, back %.4f, rot %.0f" % [String(l.id), fbs.size.x, f_depth, threshold, f_front_l, f_back_l, float(tg[l.id].rot)])
				if in_place:
					var tb := StaticBody3D.new(); var tcs := CollisionShape3D.new(); var tsh := ConcavePolygonShape3D.new()
					tsh.set_faces(tri); tcs.shape = tsh; tb.add_child(tcs); holder.add_child(tb)
					tb.name = "LotWalls_%s" % String(l.id)
					l["_inner_front"] = inner_front
					print("SEAMLESS LOT %s: own walls in collision, %d triangles, inner front along the lot forward %.4f (rot %.0f)" % [String(l.id), tri.size() / 3, inner_front, float(tg[l.id].rot)])
				else:
					var tb := StaticBody3D.new(); var tcs := CollisionShape3D.new(); var tbs := BoxShape3D.new()
					tbs.size = Vector3(l.size_x, hcls, l.size_z)
					tcs.shape = tbs; tb.add_child(tcs); holder.add_child(tb); tb.position = Vector3(l.cx, hcls / 2.0, l.cz)
				# THE TOWER STAYS. The lot is set aside for a shell: the room behind its ground-floor door, and the entry
				# trigger at the doorway it already has. Nothing about this mesh or this collider changes.
				shell_lots.append(l)
				continue
			else:
				# A MISSING ASSET MUST NOT LEAVE A HOLE IN THE WORLD. This lot keeps the same stand-in box a non-tower lot
				# gets, built from the placement it already has, so a failed asset makes the failure a visual one rather than
				# an empty footprint a player can walk through. Loud on purpose: a lot that fails to load is a fault to be
				# seen in the log, not a quiet shape change.
				var pb := StaticBody3D.new(); var pcs := CollisionShape3D.new(); var pbs := BoxShape3D.new()
				pbs.size = Vector3(l.size_x, hcls, l.size_z)
				pcs.shape = pbs; pb.add_child(pcs); holder.add_child(pb); pb.position = Vector3(l.cx, hcls / 2.0, l.cz)
				print("DISTRICT lot %s: %s is NOT loadable, so the footprint keeps a collision proxy and no tower is drawn" % [String(l.id), tp])
				push_warning("tower asset missing for lot %s: %s did not load; a proxy box stands in" % [String(l.id), tp])
		elif l.kind == "generated":
			# Hotaru: five height classes, any class per lot, neighbours must differ (not keyed by G id)
			var tries := 0
			while tries < 5:
				var h: float = classes[(ci + tries) % 5]
				var clash := false
				for p in placed:
					if absf(p.cx - l.cx) < 22.0 and absf(p.cz - l.cz) < 22.0 and p.height == h: clash = true
				if not clash:
					l["height"] = h; break
				tries += 1
			if not l.has("height"): l["height"] = classes[ci % 5]
			ci += 3
			placed.append(l)
		if not l.has("height"):
			# map v3 stores no height for these: lane houses 6 m, school 10 m, generated blocks 11 to 23 m (STREET-SYSTEM)
			l["height"] = 6.0 if l.kind == "lane_house" else 10.0
		if l.kind == "numbered" or l.kind == "school":
			_place_model(holder, l)
		else:
			# A GENERATED BLOCK GETS A SHELL, NOT A MASSING BOX. The box is what the shell replaces, so a lot that will carry
			# one is set aside here and the installer places it after the loop, when every lot has its height class.
			if l.kind == "generated" and SHELLS_ON:
				shell_lots.append(l)
				continue
			var ck := Vector2i(int(floor(l.cx / 40.0)), int(floor(l.cz / 40.0)))
			if not cells.has(ck):
				var nst := SurfaceTool.new(); nst.begin(Mesh.PRIMITIVE_TRIANGLES); cells[ck] = nst
			_block(cells[ck], l)
			nblocks += 1
			var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
			bs.size = Vector3(l.size_x, l.height, l.size_z); cs.shape = bs; body.add_child(cs)
			holder.add_child(body); body.position = Vector3(l.cx, l.height / 2.0, l.cz)
	sh.free()
	_base_darkening(placed + shell_lots)
	_install_shells(holder)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 1.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	for ck in cells:
		var mi := MeshInstance3D.new(); mi.name = "Blocks_%d_%d" % [ck.x, ck.y]; mi.mesh = cells[ck].commit()
		mi.material_override = m; holder.add_child(mi)
		far_nodes.append(mi)
	# the same material with only the cull mode changed, one pass per mode the sources actually use
	for pair in [[cells_ds, "BlocksDS", BaseMaterial3D.CULL_DISABLED], [cells_front, "BlocksFR", BaseMaterial3D.CULL_FRONT]]:
		var grp: Dictionary = pair[0]
		if grp.is_empty(): continue
		var mm2 := StandardMaterial3D.new(); mm2.vertex_color_use_as_albedo = true; mm2.roughness = 1.0
		mm2.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; mm2.cull_mode = pair[2]
		for ck in grp:
			var mi3 := MeshInstance3D.new(); mi3.name = "%s_%d_%d" % [String(pair[1]), ck.x, ck.y]
			mi3.mesh = grp[ck].commit(); mi3.material_override = mm2
			holder.add_child(mi3); far_nodes.append(mi3)
	for lk in leaf_slots:
		var li3: MeshInstance3D = leaf_slots[lk]["node"]
		li3.material_override = m
		far_nodes.append(li3)
	Quality.changed.connect(apply_quality)
	apply_quality()

# distance culling per quality tier: far chunks and far lots are hidden by the renderer, no per-frame script cost
# SHELL INSTALLATION. Hotaru designs the shells; world/shells.gd puts them on the blocks, gives each block its door trigger
# and its interior layout from the height class. With no GLB delivered yet every block gets a stand-in through the same path,
# so her first asset is a file drop. SHELLS_ON false puts the massing boxes back.
const SHELLS_ON := true
var shell_lots: Array = []
var shell_doors: Array = []
var shell_specs: Dictionary = {}
# THE MOVING LEAF. A tower's door leaf is a mesh of its own in the kit and it has to travel, so it cannot be merged into
# the cell mesh with the rest of the building. It is found by the same shape test world/shells.gd uses for a facade leaf -
# 1.85 to 2.10 high, 0.85 to 1.15 wide, 0.20 or less thin - which is the contract a delivered kit meets, so this does not
# depend on what anyone names the node.
var leaf_slots := {}          # lot id -> {node, home, dir, w, travel, door}

func _is_door_leaf(s: Vector3) -> bool:
	var wide: float = maxf(s.x, s.z); var thin: float = minf(s.x, s.z)
	return s.y >= 1.85 and s.y <= 2.10 and wide >= 0.85 and wide <= 1.15 and thin <= 0.20

func _leaf_node(mesh: Mesh, xf: Transform3D, lot_id: String, holder: Node3D, travel_m: float) -> void:
	var li := MeshInstance3D.new()
	li.name = "Leaf_%s" % lot_id
	li.mesh = mesh
	li.transform = xf
	holder.add_child(li)
	leaf_slots[lot_id] = {"node": li, "home": li.position, "dir": li.basis.x.normalized(), "w": mesh.get_aabb().size.x, "travel": travel_m, "door": Vector3.ZERO}

# THE TRAVEL. The leaf covers the opening it closes: it laps 0.020 over the jamb on each side, so the kit's 0.016 through-slot
# at each post is gone rather than narrowed. The open position is the leaf parked over the jamb and the pocket beside the
# opening, which is 0.996 on the base towers and 0.9711 on the s0975 ones. Both numbers travel with the asset in the leaf
# node's extras (slide_travel), written there when the leaf was widened, so the code reads the door's own figure rather than
# re-deriving it; the fallback below only runs for a kit that arrives without one.
func leaf_travel(lot_id: String) -> float:
	return float(leaf_slots[lot_id]["travel"]) if leaf_slots.has(lot_id) else 0.0

# Slide one lot's leaf. Along the tower's own +X, rotated into the world with the lot, so a rotated lot needs no special
# case. Tweened over LEAF_T rather than snapped: a leaf that jumps reads as a glitch, one that travels reads as a door.
# Returns false when the lot has no leaf, so a caller can tell "no door" from "door already in that state".
const LEAF_T := 0.22
func leaf_slide(lot_id: String, open: bool) -> bool:
	if not leaf_slots.has(lot_id): return false
	var s: Dictionary = leaf_slots[lot_id]
	var li: MeshInstance3D = s["node"]
	var to: Vector3 = (s["home"] as Vector3) + (s["dir"] as Vector3) * (float(s["travel"]) if open else 0.0)
	if not li.is_inside_tree():
		li.position = to
		return true
	var tw: Tween = li.get_tree().create_tween()
	tw.tween_property(li, "position", to, LEAF_T)
	return true

# Which leaf should be open for the player standing here. One at a time, and with hysteresis: a door opens inside
# LEAF_OPEN_R and only closes once the player is past LEAF_CLOSE_R, so standing on the boundary does not flicker it. The
# 1.4 m band is about a second of walking at the player's pace. Returns the lot id left open, "" for none.
const LEAF_OPEN_R := 5.0
const LEAF_CLOSE_R := 6.4
var _leaf_open := ""
func leaf_update(at: Vector3) -> String:
	var want := ""
	var best := LEAF_OPEN_R
	for k in leaf_slots:
		var dp: Vector3 = leaf_slots[k]["door"]
		var dd: float = Vector2(at.x - dp.x, at.z - dp.z).length()
		if dd < best: best = dd; want = String(k)
	if want == "" and _leaf_open != "":
		# nothing inside the open radius: keep the one we have until the player is properly away from it
		var dp2: Vector3 = leaf_slots[_leaf_open]["door"]
		if Vector2(at.x - dp2.x, at.z - dp2.z).length() < LEAF_CLOSE_R: return _leaf_open
	if want != _leaf_open:
		if _leaf_open != "": leaf_slide(_leaf_open, false)
		if want != "": leaf_slide(want, true)
		_leaf_open = want
	return _leaf_open

func leaf_open_count() -> int:
	return 1 if _leaf_open != "" else 0

func _install_shells(_holder: Node3D) -> void:
	if not SHELLS_ON or shell_lots.is_empty(): return
	var sl: Dictionary = load("res://world/shells.gd").SEAMLESS_LOTS
	var inst: Node = load("res://world/shells.gd").new()
	var sh: Node = inst   # the same instance measures the towers here; the plan is on it too
	inst.name = "ShellInstaller"
	add_child(inst)
	var tg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/towers_g.json"))
	inst.plan_lots(shell_lots, tg)
	# THE CITY'S ROOM COUNT, SAID OUT LOUD. `ready` used to be computed from a path no file is ever named after and was
	# read by nothing but a debug print, so a city of 40 lots where 25 rooms did not resolve looked like 40 lots for four
	# days. One line, every run: how many lots have a room asset and how many fall to the placeholder.
	var rooms_ready := 0
	for e2 in inst.plan:
		if bool(e2.get("ready", false)): rooms_ready += 1
	print("SHELL ROOMS: %d of %d lots resolve a room asset; %d fall to the placeholder" % [
		rooms_ready, inst.plan.size(), inst.plan.size() - rooms_ready])
	# the travel and the doorway point each leaf is driven from: the doorway the tower reports, and the trigger point on
	# the street side of it, so the leaf opens as the player walks up to the door they are about to cross.
	for e in inst.plan:
		var lid := String(e.l.id)
		if not leaf_slots.has(lid): continue
		if float(leaf_slots[lid]["travel"]) <= 0.0:
			# THE OPEN POSITION IS HALF THE OPENING PLUS HALF THE LEAF, and nothing else. The leaf is centred on the
			# doorway - measured off the assets, its x extent is -0.4953..0.4953 on s0975 and -0.5080..0.5080 on the base
			# towers, the negative of its own width on both - so it slides toward the NEAR jamb and the face it has to
			# clear is the FAR one. Travel is therefore w/2 + lw/2: 0.973059 on s0975 against a measured requirement of
			# 0.973058, and 0.998008 on the base towers.
			# This used to subtract a near-jamb allowance, 0.062 * (w / 1.10), which pulled every leaf back by 53.9 mm on
			# s0975 and left that much of the opening still covered: the doors never quite opened. The comment above the
			# old line claimed .996 for the base towers while the line computed .930, so the intent was written down and
			# the code did not implement it, which is how it survived.
			var lw := float(leaf_slots[lid]["w"])
			if bool(e.door.measured):
				leaf_slots[lid]["travel"] = float(e.door.w) * 0.5 + lw * 0.5
			else:
				leaf_slots[lid]["travel"] = lw * 0.98
		var dp: Array = inst.door_for(e)["p"]
		leaf_slots[lid]["door"] = Vector3(float(dp[0]), 0.0, float(dp[2]))
	var ready := 0
	var held := 0
	var held_leaf := 0
	var held_room := 0
	for e in inst.plan:
		# ENTRY GATE: a lot is enterable only with a real leaf and a room inside the building (see world/shells.gd). The
		# painted door stays in the tower mesh either way; what the gate removes is the trigger that teleports the player
		# into a room built 300 m away.
		if inst.lot_enterable(e):
			var dr: Dictionary = inst.door_for(e)
			# A ROOM BUILT IN PLACE NEEDS ITS OWN ORIGIN AND YAW, and its front plane on the shell's inner face: the room is a
			# lining, so it starts where the tower's front wall ends, not at the lot's centre.
			if sl.has(String(e.l.id)):
				var hz_room: float = float(inst.spec_for(e).hz)
				var inner: float = float(e.l.get("_inner_front", -3.85))
				dr["seamless"] = true
				# THE ROOM'S ORIGIN TURNS WITH THE LOT TOO. _inner_front is now a distance along the lot's own forward axis,
				# so the origin is the lot centre pushed that far forward - on a rot-0 lot this is the old world-z answer,
				# on a rot-90 lot it is the same point on the lot's own front.
				var ryaw: float = deg_to_rad(float(e.rot))
				var rfwd: Vector3 = Basis(Vector3.UP, ryaw) * Vector3(0, 0, 1)
				var org_w: Vector3 = Vector3(float(e.l.cx), 0.0, float(e.l.cz)) + rfwd * (inner + hz_room)
				dr["org"] = [org_w.x, 0.0, org_w.z]
				dr["threshold"] = float(e.l.get("_threshold", 0.0))
				# THE JOIN. The room's floor has to reach the building's outer face, or the top of the stoop is the edge of
				# a pit the width of the wall. The wall's own thickness is the distance between the inner face and the door's
				# outer plane, both already measured here.
				dr["floor_out"] = inner - float(sh._tower_door(String(e.tower)).get("z", -4.15))
				dr["yaw"] = deg_to_rad(float(e.rot))
				# THE APERTURE, for the crossing test: the opening's width and its head, both measured off the lot's own
				# wall above. Entry is a crossing of this opening, so the door has to carry its numbers.
				dr["dw"] = float(sh._tower_door(String(e.tower)).get("w", 0.98))
				dr["head"] = float(e.l.get("_head", 0.0))
			shell_doors.append(dr)
		else:
			held += 1
			if not inst.facade_leaf(String(e.tower)): held_leaf += 1
			if not bool(e.get("room_inside", false)): held_room += 1   # room_inside is SEAMLESS_LOTS.has(l.id), a rollout allowlist - not a geometric test
		var sp: Dictionary = inst.spec_for(e)
		shell_specs[String(sp.kind)] = sp
		if bool(e.ready): ready += 1
	print("SHELLS planned=%d with_asset=%d door_measured=%d enterable=%d held=%d (no leaf node %d, lot not in SEAMLESS_LOTS %d)" % [inst.plan.size(), ready, inst.plan.filter(func(e): return bool(e.door.measured)).size(), shell_doors.size(), held, held_leaf, held_room])

var far_nodes: Array = []
func apply_quality() -> void:
	var d: float = float(Quality.cfg().draw_dist)
	for n in far_nodes:
		(n as GeometryInstance3D).visibility_range_end = d
		(n as GeometryInstance3D).visibility_range_end_margin = 8.0
		(n as GeometryInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

func _block(st: SurfaceTool, l: Dictionary) -> void:
	# placeholder massing box for generated blocks and lane houses: one vertex-coloured mesh for all of them
	var h := float(hash(str(l.id)) % 1000) / 1000.0
	var c := Color.from_hsv(0.08 + h * 0.04, 0.05 + h * 0.05, 0.74 + h * 0.08)   # flat warm grey-beige (was a cream to green spread)
	var x0: float = l.x0; var x1: float = l.x1; var z0: float = l.z0; var z1: float = l.z1; var y: float = l.height
	var v := [Vector3(x0,0,z0), Vector3(x1,0,z0), Vector3(x1,0,z1), Vector3(x0,0,z1), Vector3(x0,y,z0), Vector3(x1,y,z0), Vector3(x1,y,z1), Vector3(x0,y,z1)]
	var faces := [[0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7], [4,5,6,7]]
	for f in faces:
		var a: Vector3 = v[f[0]]; var b: Vector3 = v[f[1]]; var d: Vector3 = v[f[2]]
		var n := (b - a).cross(d - b).normalized()
		var shade := 1.0 if f == faces[4] else 0.82
		st.set_color(c * shade)
		st.set_normal(n)
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[f[k]])
	# window grid on the four sides: small dark quads 0.15 m proud of the wall, 3 m bays and 3.2 m floors, ground floor left blank. Same mesh and material, no extra draws.
	var wcol := Color(0.30, 0.37, 0.47)
	for f in [[0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7]]:
		var a: Vector3 = v[f[0]]; var b: Vector3 = v[f[1]]
		var run := a.distance_to(b); var along := (b - a) / run
		var nrm := (b - a).cross(v[f[2]] - b).normalized()
		var bays := int(floor(run / 3.0))
		if bays < 1: continue
		var bw := run / float(bays)
		var floors := int(floor((y - 3.2) / 3.2))
		for fl in range(floors):
			var wy := 3.2 + float(fl) * 3.2 + 0.7
			for bi in range(bays):
				var u0 := float(bi) * bw + bw * 0.22; var u1 := float(bi) * bw + bw * 0.78
				var p0 := a + along * u0 + Vector3(0, wy, 0) - nrm * 0.15
				var p1 := a + along * u1 + Vector3(0, wy, 0) - nrm * 0.15
				var p2 := p1 + Vector3(0, 1.5, 0); var p3 := p0 + Vector3(0, 1.5, 0)
				st.set_color(wcol); st.set_normal(-nrm)
				for q in [p0, p1, p2, p0, p2, p3]: st.add_vertex(q)

# Hotaru exteriors v3: name -> [file, half_depth, door kind, door xs]
const EXT := {
	"shop_cafe": ["cafe", 2.95, "h", [-0.49]],
	"shop_konbini": ["konbini", 2.8, "s", [-0.43, 0.43]],
	"shop_ramen": ["ramen", 1.95, "s1", [0.0]],
	"shop_bakery": ["bakery", 2.3, "h", [-0.52]],
	"shop_supermarket": ["supermarket", 3.8, "s", [-0.58, 0.58]],
	"shop_library": ["library", 3.3, "hd", [-0.92, 0.92]],
	"shop_pharmacy": ["pharmacy", 2.2, "s", [-0.41, 0.41]],
	"shop_boutique": ["boutique", 2.2, "h", [1.3]],
	"station_exterior": ["station", 4.0, "s", [-0.59, 0.59]],
	"home_exterior": ["home", 3.2, "h", [-0.5]],
	"apartment_b": ["apartment_b", 4.0, "hd", [-0.85, 0.85]],
	"house_a": ["house_a", 2.3, "h", [-0.5]],
	"house_b": ["house_b", 2.5, "h", [-0.5]],
	"apartment_a": ["apartment_a", 2.5, "hd", [-0.85, 0.85]],
	"school": ["school", 6.5, "hd", [-4.5, -1.5]],
}
# Hotaru shops v1.4 (round 5): the five core shops resized to their lots. One GLB each: body + two door leaves with a "doors_open" animation, no LOD file.
# name -> [file, half_depth (door plane is 0.14 m in front of the body), door centre local x]
const V14 := {
	"shop_cafe": ["cafe", 3.3, 1.02], "shop_konbini": ["convenience", 3.25, 1.17], "shop_ramen": ["ramen", 2.2, 0.295],
	"shop_bakery": ["bakery", 2.45, 0.87], "shop_pharmacy": ["pharmacy", 2.65, 1.02],
}
var anim_doors: Array = []  # {ap, center(world), st}: 0 closed, 1 opening, 2 open, 3 closing
const SLIDE := {"konbini": 0.85, "ramen": 0.9, "supermarket": 1.1, "pharmacy": 0.8, "station": 1.1}
const LOD_DIST := 60.0
var door_leaves: Array = []  # {node, closed, open, center(world), }

func _glb(path: String) -> Node3D:
	var ps = load(path)
	return null if ps == null else ps.instantiate()

# CONTACT DARKENING AT THE BUILDING BASES. A building that meets the pavement with nothing dark under it reads as
# pasted onto the ground, which is half of what "floating" means in this scene. One MultiMesh and one draw call for the
# whole district: the same multiply-blend radial texture the player's own blob uses, one quad per placed lot, sized to
# the footprint plus 0.7 m so the darkening sits under the wall and dies out on the pavement instead of ending in a
# hard line. No texture file, no new asset, and no SSAO - the phone tier cannot pay for screen-space occlusion.
func _base_darkening(placed: Array) -> void:
	if placed.is_empty(): return
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64; gt.height = 64
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 1.0), Color(0, 0, 0, 0.55), Color(1, 1, 1, 0)])
	gt.gradient = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = gt
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	var q := PlaneMesh.new(); q.size = Vector2(1.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = placed.size()
	for i: int in placed.size():
		var l: Dictionary = placed[i]
		var basis := Basis(Vector3.UP, deg_to_rad(float(l.get("yaw", 0.0))))
		basis = basis.scaled(Vector3(float(l.size_x) + 0.7, 1.0, float(l.size_z) + 0.7))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(float(l.cx), 0.44, float(l.cz))))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BaseDarkening"
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _place_model(holder: Node3D, l: Dictionary) -> void:
	var ex = EXT.get(l.name)
	var v14 = V14.get(l.name)
	if v14 != null: ex = [v14[0], v14[1], "", []]
	var inst: Node3D
	if v14 != null: inst = _glb("res://assets/models/shops_v14/shop_%s_exterior.glb" % v14[0])
	elif ex != null: inst = _glb("res://assets/models/exteriors_v3/ext_%s_v3.glb" % ex[0])
	else: inst = _glb("res://assets/models/layout/%s.glb" % l.name)
	if inst == null:
		push_warning("missing model " + str(l.name)); return
	inst.name = "L%s_%s" % [l.id, l.name]
	inst.position = Vector3(l.origin_x, 0, l.origin_z)
	inst.rotation_degrees.y = l.yaw
	holder.add_child(inst)
	var box := _aabb(inst)
	if v14 != null:
		for g in inst.find_children("*", "GeometryInstance3D", true, false):
			if String(g.name).contains("_door_"):
				g.visibility_range_end = 30.0; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # door leaves are small: no shadow pass, hidden beyond 30 m
			else: far_nodes.append(g)
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null:
			anim_doors.append({"ap": ap, "center": inst.to_global(Vector3(v14[2], 0, -(float(v14[1]) + 0.14))), "st": 0})
	elif ex != null:
		for g in inst.find_children("*", "GeometryInstance3D", true, false):
			g.visibility_range_end = LOD_DIST; g.visibility_range_end_margin = 4.0
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		var lod := _glb("res://assets/models/exteriors_v3/ext_%s_v3_lod1.glb" % ex[0])
		if lod != null:
			lod.name = "LOD1"; inst.add_child(lod)
			for g in lod.find_children("*", "GeometryInstance3D", true, false):
				g.visibility_range_begin = LOD_DIST; g.visibility_range_begin_margin = 4.0
				far_nodes.append(g)
		_doors(inst, ex, l)
	else:
		for g in inst.find_children("*", "GeometryInstance3D", true, false): far_nodes.append(g)
	if box.size != Vector3.ZERO:
		# collider = the model's bounds clipped to its lot rectangle, so street-side props (signs, umbrellas) never block the sidewalk
		# and the front stoop/terrace (local z in front of the body, Hotaru half_depth) stays walkable so doors can be reached
		var z0: float = box.position.z
		if ex != null: z0 = maxf(z0, -float(ex[1]))
		var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
		for cx in [box.position.x, box.end.x]:
			for cz in [z0, box.end.z]:
				var w := inst.to_global(Vector3(cx, 0, cz))
				lo = Vector2(minf(lo.x, w.x), minf(lo.y, w.z)); hi = Vector2(maxf(hi.x, w.x), maxf(hi.y, w.z))
		lo = Vector2(maxf(lo.x, float(l.x0)), maxf(lo.y, float(l.z0))); hi = Vector2(minf(hi.x, float(l.x1)), minf(hi.y, float(l.z1)))
		if hi.x - lo.x > 0.5 and hi.y - lo.y > 0.5:
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
			bs.size = Vector3((hi.x - lo.x) * 0.96, box.size.y, (hi.y - lo.y) * 0.96)
			cs.shape = bs; body.add_child(cs)
			holder.add_child(body)
			body.global_position = Vector3((lo.x + hi.x) / 2.0, box.size.y / 2.0, (lo.y + hi.y) / 2.0)

func _doors(inst: Node3D, ex: Array, l: Dictionary) -> void:
	var kind: String = ex[2]
	var names: Array = []
	var f: String = ex[0]
	match kind:
		"h": names = ["door_hinged"]
		"hd": names = ["door_hinged_L", "door_hinged_R"]
		"s": names = ["door_slide_L", "door_slide_R"]
		"s1": names = ["door_slide"]
	for i in names.size():
		var leaf := _glb("res://assets/models/exteriors_v3/ext_%s_v3_%s.glb" % [f, names[i]])
		if leaf == null: continue
		leaf.name = names[i]
		leaf.position = Vector3(ex[3][i], 0, -(float(ex[1]) + 0.12))
		inst.add_child(leaf)
		for g in leaf.find_children("*", "GeometryInstance3D", true, false):
			g.visibility_range_end = 40.0
		var open := leaf.position
		var rot := 0.0
		if kind.begins_with("s"):
			var sx: float = SLIDE.get(f, 0.9)
			var dir := -1.0 if names[i].ends_with("L") else 1.0
			if kind == "s1": dir = 1.0
			open = leaf.position + Vector3(dir * sx, 0, 0)
		else:
			rot = 90.0 * (1.0 if names[i].ends_with("L") or kind == "h" else -1.0)
		door_leaves.append({"node": leaf, "closed": leaf.position, "open": open, "rot": rot, "t": 0.0,
			"center": inst.to_global(Vector3(ex[3][i], 0, -(float(ex[1]) + 0.12)))})

var player_ref: Node3D
func _process(delta: float) -> void:
	_tl_tick(delta)
	if player_ref == null: return
	var pp := player_ref.global_position
	for ad in anim_doors:
		var ap: AnimationPlayer = ad.ap
		var near: bool = pp.distance_to(ad.center) < 3.5
		if not ap.is_playing():
			if ad.st == 1: ad.st = 2
			elif ad.st == 3: ad.st = 0
		if near and (ad.st == 0 or ad.st == 3): ap.play("doors_open"); ad.st = 1
		elif not near and ad.st == 2: ap.play_backwards("doors_open"); ad.st = 3
	if door_leaves.is_empty(): return
	for dl in door_leaves:
		var near: bool = pp.distance_to(dl.center) < 3.5
		var t: float = move_toward(dl.t, 1.0 if near else 0.0, delta * 2.5)
		if t == dl.t: continue
		dl.t = t
		var n: Node3D = dl.node
		n.position = dl.closed.lerp(dl.open, t)
		n.rotation_degrees.y = dl.rot * t

func _aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var a: AABB = mi.get_aabb()
		# bring into the instance's local frame
		var t: Transform3D = (n as Node3D).global_transform.affine_inverse() * mi.global_transform
		a = t * a
		out = a if first else out.merge(a)
		first = false
	return out

var _tl_mats := {}
var _tl_t := 0.0
func _tl_collect(n: Node) -> void:
	for c in n.get_children():
		_tl_collect(c)
	var msh: Mesh = null
	if n is MeshInstance3D: msh = (n as MeshInstance3D).mesh
	elif n is MultiMeshInstance3D: msh = (n as MultiMeshInstance3D).multimesh.mesh
	if msh != null:
		for i in msh.get_surface_count():
			var mat := msh.surface_get_material(i)
			if mat is StandardMaterial3D and String(mat.resource_name).begins_with("EM_lens_"):
				var lk := String(mat.resource_name)[8]
				if not _tl_mats.has(lk): _tl_mats[lk] = []
				if not (_tl_mats[lk] as Array).has(mat): (_tl_mats[lk] as Array).append(mat)
func _tl_tick(dt: float) -> void:
	if _tl_mats.is_empty(): return
	_tl_t = fmod(_tl_t + dt, 20.0)
	var st := "g" if _tl_t < 8.0 else ("y" if _tl_t < 10.0 else "r")
	for k in _tl_mats:
		for mt in _tl_mats[k]: (mt as StandardMaterial3D).emission_energy_multiplier = 1.5 if k == st else 0.0

func _traffic_lights() -> void:
	# Japan, left-hand traffic, red on the right of every pole (Hotaru traffic_jp_5m5 v1.1 + _rp). No negative scales: the signal at each corner faces the traffic that stops there
	# (north corners face -Z, south corners face +Z). Left-curb pole (driver's left): original model, arm to the right. Right-curb pole: _rp model, arm to the left.
	var tl: Dictionary = data.traffic_lights
	var groups := {"res://assets/models/nightglow/traffic_jp_5m5.glb": [] as Array[Transform3D], "res://assets/models/nightglow/traffic_jp_5m5_rp.glb": [] as Array[Transform3D]}
	var keys: Array = groups.keys()
	for zc in tl.z_centres:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var yaw := 180.0 if sz < 0.0 else 0.0
				var left_curb: bool = (sx > 0.0) == (sz < 0.0)   # sz<0: driver heads +Z, his left curb is +X; sz>0: driver heads -Z, left curb is -X
				(groups[keys[0] if left_curb else keys[1]] as Array).append(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(sx * tl.x, 0.35, zc + sz * tl.dz)))
	for gp in keys:
		var ps = load(gp)
		if ps == null: continue
		var xfs: Array = groups[gp]
		var tmpl: Node3D = ps.instantiate()
		for n in tmpl.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mi.mesh; mm.instance_count = xfs.size()
			var local: Transform3D = tmpl.global_transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else mi.transform
			for k in xfs.size(): mm.set_instance_transform(k, (xfs[k] as Transform3D) * local)
			var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
			_tl_collect(mmi)
		tmpl.free()
