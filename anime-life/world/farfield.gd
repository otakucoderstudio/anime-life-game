extends Node3D
# Map v6 far field (data/map_v6.json). Everything here is a PLACEHOLDER: flat road/sidewalk quads, plain massing boxes per lot,
# a sea strip, and Hotaru's hotel/seafront models. The v4 core rect is never touched. One mesh + one collider body per 80 m chunk,
# hidden by visibility range so only nearby chunks cost draw calls.
const DATA := "res://data/map_v6.json"
const CHUNK := 80.0
var player_ref: Node3D
var far_nodes: Array = []   # [node, multiplier]
var stats := {"chunks": 0, "lots": 0, "models": 0}

const DCOL := {
	"Informal village": Color(0.62, 0.55, 0.47), "Old town (houses + alleys)": Color(0.72, 0.62, 0.50),
	"East town (houses + alleys)": Color(0.70, 0.66, 0.58), "Military facility": Color(0.45, 0.50, 0.42),
	"Prison": Color(0.55, 0.55, 0.58), "Airport": Color(0.70, 0.72, 0.76), "Seafront attractions": Color(0.85, 0.70, 0.55),
	"Hills / onsen": Color(0.60, 0.70, 0.55), "Hotel district": Color(0.9, 0.85, 0.75), "Corporate / business": Color(0.60, 0.68, 0.78)}
const DHEIGHT := {"Informal village": 4.0, "Old town (houses + alleys)": 6.0, "East town (houses + alleys)": 7.0, "Military facility": 6.0,
	"Prison": 8.0, "Airport": 10.0, "Seafront attractions": 0.4, "Hills / onsen": 5.0, "Hotel district": 0.3, "Corporate / business": 0.3}
# models: file, position, yaw (deg). Hotel back edge sits on the plot's south edge z=-164 (lobby canopy sticks out toward the sea).
const MODELS := [
	["hotel_b_resort", -99.0, -164.0, 11.5, true], ["hotel_a_tower", -46.0, -164.0, 10.95, true], ["hotel_c_ryokan", -23.0, -164.0, 9.05, true],
	["hotel_c_ryokan", 23.0, -164.0, 9.05, true], ["hotel_c_ryokan", 47.0, -164.0, 9.05, true], ["hotel_b_resort", 99.0, -164.0, 11.5, true],
	["corp_b_stepped", 141.0, -130.0, 0.0, true, "corporate"], ["corp_c_round", 199.0, -130.0, 0.0, true, "corporate"],
	["corp_a_slab", 141.0, -69.0, 0.0, true, "corporate"], ["corp_b_stepped", 199.0, -69.0, 0.0, true, "corporate"],
	["corp_c_round", 141.0, -5.0, 0.0, true, "corporate"], ["corp_b_stepped", 199.0, -5.0, 0.0, true, "corporate"],
	["sea_shrine", -135.0, -172.0, 5.9, true], ["sea_torii", -135.0, -183.0, 0.45, false], ["sea_ferris_wheel", 286.0, -155.0, 3.0, false],
	["sea_lighthouse", -170.0, -187.0, 3.5, true], ["sea_beach_set", 40.0, -187.0, 3.0, false], ["sea_beach_set", -10.0, -187.0, 3.0, false],
	["sea_night_stall", 130.0, -172.0, 1.0, false], ["sea_night_stall", 138.0, -172.0, 1.0, false], ["sea_night_stall", 146.0, -172.0, 1.0, false],
	["sea_night_stall", 154.0, -172.0, 1.0, false], ["sea_night_stall", 162.0, -172.0, 1.0, false],
	["sea_pier_40m", -80.0, -205.0, 0.0, false], ["sea_pier_40m", -80.0, -246.0, 0.0, false]]
var core: Array

func build() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	core = d.core_rect
	var ext: Dictionary = d.extent
	_ground(d)
	var chunks := {}
	for r in d.roads: _road(chunks, r, float(d.road_w), float(d.sidewalk))
	for l in d.lots: _lot(chunks, l)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 1.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	for ck in chunks:
		var c: Dictionary = chunks[ck]
		var mi := MeshInstance3D.new(); mi.name = "FarChunk_%d_%d" % [ck.x, ck.y]
		mi.mesh = c.st.commit(); mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = c.origin
		add_child(mi); far_nodes.append([mi, 1.5])
		if c.body.get_child_count() > 0:
			c.body.position = c.origin; add_child(c.body)
		else: c.body.free()
		stats.chunks += 1
	_models()
	_labels(d)
	Quality.changed.connect(apply_quality)
	apply_quality()

func apply_quality() -> void:
	var dd: float = float(Quality.cfg().draw_dist)
	for e in far_nodes:
		var g := e[0] as GeometryInstance3D
		g.visibility_range_end = dd * float(e[1]); g.visibility_range_end_margin = 8.0
		g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

func _chunk(chunks: Dictionary, x: float, z: float) -> Dictionary:
	var k := Vector2i(int(floor(x / CHUNK)), int(floor(z / CHUNK)))
	if not chunks.has(k):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		chunks[k] = {"st": st, "origin": Vector3((k.x + 0.5) * CHUNK, 0, (k.y + 0.5) * CHUNK), "body": StaticBody3D.new()}
	return chunks[k]

func _quad(c: Dictionary, x0: float, x1: float, z0: float, z1: float, y: float, col: Color) -> void:
	var st: SurfaceTool = c.st; var o: Vector3 = c.origin
	var a := Vector3(x0, y, z0) - o; var b := Vector3(x1, y, z0) - o; var cc := Vector3(x1, y, z1) - o; var dd := Vector3(x0, y, z1) - o
	st.set_color(col); st.set_normal(Vector3.UP)
	for v in [a, b, cc, a, cc, dd]: st.add_vertex(v)

func _ground(d: Dictionary) -> void:
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.45, 0.60, 0.40); gm.roughness = 1.0
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.91, 0.85, 0.67); sm.roughness = 1.0
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.43, 0.63, 0.77); wm.roughness = 0.6
	var ex: Dictionary = d.extent
	_flat("FarGround", ex.x[0], ex.x[1], -190.0, ex.z[1], -0.04, gm)
	_flat("Beach", ex.x[0], ex.x[1], -190.0, -184.0, -0.03, sm)
	_flat("Sea", ex.x[0], ex.x[1], ex.z[0], -190.0, -0.35, wm)
	var body := StaticBody3D.new(); body.name = "FarGroundBody"
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(ex.x[1] - ex.x[0], 1, ex.z[1] + 190.0); cs.shape = bs
	body.position = Vector3((ex.x[0] + ex.x[1]) / 2.0, -0.55, (ex.z[1] - 190.0) / 2.0); body.add_child(cs); add_child(body)
	var wall := StaticBody3D.new(); wall.name = "SeaWall"
	var wc := CollisionShape3D.new(); var wb := BoxShape3D.new(); wb.size = Vector3(ex.x[1] - ex.x[0], 6, 2); wc.shape = wb
	wall.position = Vector3((ex.x[0] + ex.x[1]) / 2.0, 3, -197.0); wall.add_child(wc); add_child(wall)

func _flat(nm: String, x0: float, x1: float, z0: float, z1: float, y: float, mat: Material) -> void:
	var mi := MeshInstance3D.new(); mi.name = nm
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	var a := Vector3(x0, y, z0); var b := Vector3(x1, y, z0); var c := Vector3(x1, y, z1); var d := Vector3(x0, y, z1)
	for v in [a, b, c, a, c, d]: st.add_vertex(v)
	mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _road(chunks: Dictionary, r: Dictionary, w: float, sw: float) -> void:
	var h := w / 2.0
	var segs := [Vector2(minf(r.a, r.b), maxf(r.a, r.b))]
	var along_x: bool = r.axis == "x"
	# cut the part that lies inside the v4 core so the core roads stay untouched
	var lo: float = core[2] if along_x else core[0]; var hi: float = core[3] if along_x else core[1]
	if r.c + h > lo and r.c - h < hi:
		var cl: float = core[0] if along_x else core[2]; var ch: float = core[1] if along_x else core[3]
		var out := []
		for s in segs:
			if s.x < cl: out.append(Vector2(s.x, minf(s.y, cl)))
			if s.y > ch: out.append(Vector2(maxf(s.x, ch), s.y))
		segs = out
	for s in segs:
		# step in chunk-sized pieces so each piece belongs to one chunk
		var p: float = s.x
		while p < s.y - 0.01:
			var q: float = minf(s.y, (floor(p / CHUNK) + 1.0) * CHUNK)
			# across-axis pieces too: roads are 13 + 2*5.4 m wide, nearly always inside one chunk row; use the centre line chunk
			var mid := (p + q) / 2.0
			var c: Dictionary = _chunk(chunks, mid if along_x else r.c, r.c if along_x else mid)
			if along_x:
				_quad(c, p, q, r.c - h - sw, r.c + h + sw, 0.015, Color(0.84, 0.81, 0.75))
				_quad(c, p, q, r.c - h, r.c + h, 0.03, Color(0.46, 0.45, 0.48))
			else:
				_quad(c, r.c - h - sw, r.c + h + sw, p, q, 0.015, Color(0.84, 0.81, 0.75))
				_quad(c, r.c - h, r.c + h, p, q, 0.03, Color(0.46, 0.45, 0.48))
			p = q

func _lot(chunks: Dictionary, l: Array) -> void:
	var dist: String = l[1]
	if (dist.begins_with("Old town") or dist.begins_with("East town")) and l.size() > 7:
		_house(chunks, l); return
	if dist == "Hotel district" or dist == "Corporate / business": return  # Hotaru models stand on these plots
	var hgt: float = DHEIGHT.get(dist, 5.0)
	var jit := float(hash(str(l[0])) % 1000) / 1000.0
	if dist == "Informal village": hgt = 3.0 + jit * 2.5
	elif dist.begins_with("Old town") or dist.begins_with("East"): hgt = 5.0 + jit * 3.0
	var col: Color = (DCOL.get(dist, Color(0.7, 0.7, 0.7)) as Color).lightened(jit * 0.12)
	var cx: float = (l[2] + l[3]) / 2.0; var cz: float = (l[4] + l[5]) / 2.0
	var sx: float = l[3] - l[2]; var sz: float = l[5] - l[4]
	var c: Dictionary = _chunk(chunks, cx, cz)
	var o: Vector3 = c.origin
	var rot := deg_to_rad(float(l[6]))
	var bas := Basis(Vector3.UP, rot)
	var st: SurfaceTool = c.st
	var hx := sx / 2.0; var hz := sz / 2.0
	var v: Array = []
	for yy in [0.0, hgt]:
		for p in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
			v.append(Vector3(cx, 0, cz) - o + bas * Vector3(p.x, yy, p.y))
	var faces := [[0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7], [4,5,6,7]]
	for f in faces:
		var a: Vector3 = v[f[0]]; var b: Vector3 = v[f[1]]; var dd: Vector3 = v[f[2]]
		st.set_color(col * (1.0 if f == faces[4] else 0.8)); st.set_normal((b - a).cross(dd - b).normalized())
		for k in [0, 1, 2, 0, 2, 3]: st.add_vertex(v[f[k]])
	if hgt > 1.0:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(sx, hgt, sz); cs.shape = bs
		cs.transform = Transform3D(bas, Vector3(cx, hgt / 2.0, cz) - o); (c.body as StaticBody3D).add_child(cs)
	stats.lots += 1

var house_xf := {}   # chunk key -> variant -> Array[[Transform3D, Color]]
func _house(chunks: Dictionary, l: Array) -> void:
	var cx: float = (l[2] + l[3]) / 2.0; var cz: float = (l[4] + l[5]) / 2.0
	var k := Vector2i(int(floor(cx / CHUNK)), int(floor(cz / CHUNK)))
	var jit := float(hash(str(l[0])) % 1000) / 1000.0
	var variant := int(hash(str(l[0]) + "v") % 6)
	var yaw := deg_to_rad(float(l[7]))
	# model is 9.3 m deep on an 8 m lot: front garden sticks 1.3 m into the 3 m alley, so shift back by 0.65 m
	var off := 0.65 if is_equal_approx(float(l[7]), 0.0) else -0.65
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(cx, 0, cz + off))
	if not house_xf.has(k): house_xf[k] = {}
	if not house_xf[k].has(variant): house_xf[k][variant] = []
	house_xf[k][variant].append([xf, Color(0.86 + jit * 0.14, 0.86 + fmod(jit * 7.0, 1.0) * 0.14, 0.86 + fmod(jit * 13.0, 1.0) * 0.14)])
	# collider on the shared chunk body (box 7 x 6 x 8)
	var c: Dictionary = _chunk(chunks, cx, cz)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(7, 6, 8); cs.shape = bs
	cs.position = Vector3(cx, 3.0, cz) - (c.origin as Vector3); (c.body as StaticBody3D).add_child(cs)
	stats.lots += 1

const HOUSES := ["ot_house_1_cream", "ot_house_2_garage", "ot_house_3_flat", "ot_house_4_bungalow", "ot_house_5_garage_balcony", "ot_house_6_tall"]
func _house_multimeshes() -> void:
	var meshes := []
	for hn in HOUSES:
		var ps = load("res://assets/models/oldtown/%s.glb" % hn)
		var mesh: Mesh = null
		if ps != null:
			var inst: Node = ps.instantiate()
			var mi: MeshInstance3D = null
			for g in inst.find_children("*", "MeshInstance3D", true, false): mi = g; break
			if mi != null: mesh = mi.mesh
			inst.free()
		meshes.append(mesh)
	for k in house_xf:
		for variant in house_xf[k]:
			var mesh: Mesh = meshes[variant]
			if mesh == null: continue
			var arr: Array = house_xf[k][variant]
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
			mm.mesh = mesh; mm.instance_count = arr.size()
			for i in arr.size():
				mm.set_instance_transform(i, arr[i][0]); mm.set_instance_color(i, arr[i][1])
			var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.name = "Houses_%d_%d_v%d" % [k.x, k.y, variant]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.custom_aabb = AABB(Vector3(k.x * CHUNK - 10, -2, k.y * CHUNK - 10), Vector3(CHUNK + 20, 20, CHUNK + 20))
			add_child(mmi); far_nodes.append([mmi, 1.0]); stats.models += 1

func _models() -> void:
	_house_multimeshes()
	for m in MODELS:
		var dir: String = m[5] if m.size() > 5 else "seafront"
		var ps = load("res://assets/models/%s/%s.glb" % [dir, m[0]])
		if ps == null: continue
		var n: Node3D = ps.instantiate(); n.name = m[0]
		var zc: float = m[2] - (m[3] if String(m[0]).begins_with("hotel_") else 0.0)
		m = m.duplicate(); m[2] = zc
		n.position = Vector3(m[1], 0, zc); add_child(n); stats.models += 1
		for g in n.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			far_nodes.append([g, 2.0 if dir != "corporate" else 4.0])
		if m[4]:
			var aabb := AABB(); var first := true
			for g in n.find_children("*", "MeshInstance3D", true, false):
				var ab: AABB = (g as MeshInstance3D).get_aabb()
				aabb = ab if first else aabb.merge(ab); first = false
			var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
			bs.size = aabb.size; cs.shape = bs; body.position = Vector3(m[1], aabb.size.y / 2.0, m[2]) + Vector3(aabb.get_center().x, 0, aabb.get_center().z)
			body.add_child(cs); add_child(body)

func _labels(d: Dictionary) -> void:
	var cen := {}
	for l in d.lots:
		var e: Array = cen.get(l[1], [0.0, 0.0, 0])
		e[0] += (l[2] + l[3]) / 2.0; e[1] += (l[4] + l[5]) / 2.0; e[2] += 1; cen[l[1]] = e
	for k in cen:
		var e: Array = cen[k]
		var t := Label3D.new(); t.text = ("PLACEHOLDER: %s" % k) if not (k.begins_with("Old town") or k.begins_with("East") or k.begins_with("Hotel") or k.begins_with("Corporate")) else ""; t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		t.font_size = 96; t.pixel_size = 0.03; t.modulate = Color(1, 0.3, 0.2); t.no_depth_test = true
		t.position = Vector3(e[0] / e[2], 30, e[1] / e[2]); add_child(t)
		t.visibility_range_end = 160.0
