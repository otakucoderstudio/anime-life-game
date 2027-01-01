extends Node3D
# Map v7 far field (data/map_v7.json). Everything here is a PLACEHOLDER: flat road/sidewalk quads, plain massing boxes per lot,
# a sea strip, and Hotaru's hotel/seafront models. The v4 core rect is never touched. One mesh + one collider body per 80 m chunk,
# hidden by visibility range so only nearby chunks cost draw calls.
const DATA := "res://data/map_v7.json"
const CHUNK := 80.0
const INF3_MAX_RANGE := 80.0
const INF3_CELL := 40.0   # informal v3 kits are about 1.6k tris each: smaller MultiMesh cells so distance culling is finer
var player_ref: Node3D
var far_nodes: Array = []   # [node, multiplier]
var stats := {"chunks": 0, "lots": 0, "models": 0, "aprons": 0, "doorways": 0, "porches": 0}

const DCOL := {
	"West homes (old village)": Color(0.80, 0.62, 0.45),
	"Informal village": Color(0.62, 0.55, 0.47), "Old town (houses + alleys)": Color(0.72, 0.62, 0.50),
	"East town (houses + alleys)": Color(0.70, 0.66, 0.58), "Military facility": Color(0.45, 0.50, 0.42),
	"Prison": Color(0.55, 0.55, 0.58), "Airport": Color(0.70, 0.72, 0.76), "Seafront attractions": Color(0.85, 0.70, 0.55),
	"Hills / onsen": Color(0.60, 0.70, 0.55), "Hotel district": Color(0.9, 0.85, 0.75), "Corporate / business": Color(0.60, 0.68, 0.78)}
const DHEIGHT := {"Informal village": 4.0, "Old town (houses + alleys)": 6.0, "East town (houses + alleys)": 7.0, "Military facility": 6.0,
	"Prison": 8.0, "Airport": 10.0, "Seafront attractions": 0.4, "Hills / onsen": 5.0, "Hotel district": 0.3, "Corporate / business": 0.3}
# models: file, position, yaw (deg). Hotel back edge sits on the plot's south edge z=-164 (lobby canopy sticks out toward the sea).
const MODELS := [
	["hotel_b_resort", -99.0, -164.0, 9.75, true], ["hotel_a_tower", -46.0, -164.0, 9.0, true], ["hotel_c_ryokan", -23.0, -164.0, 9.55, true],
	["hotel_c_ryokan", 23.0, -164.0, 9.55, true], ["hotel_c_ryokan", 47.0, -164.0, 9.55, true],
	["corp_c_round", 199.0, -125.0, 0.0, true, "corporate"],
	["corp_b_stepped", 199.0, -69.0, 0.0, true, "corporate"],   # corp_a_slab at (141,-69) stood inside the east mall footprint and is replaced by the mall (world/mall.gd)
	["corp_c_round", 141.0, -5.0, 0.0, true, "corporate"], ["corp_b_stepped", 199.0, -5.0, 0.0, true, "corporate"],
	["mil_barracks_a", -201.0, 131.0, 0.0, true, "military"], ["mil_barracks_b", -175.0, 131.0, 0.0, true, "military"], ["mil_barracks_c", -149.0, 131.0, 0.0, true, "military"],
	["mil_hq", -194.0, 161.0, 0.0, true, "military"], ["mil_depot", -152.0, 167.0, 0.0, true, "military"],
	["mil_watchtower", -220.0, 112.0, 0.0, true, "military"], ["mil_watchtower", -130.0, 112.0, 0.0, true, "military"],
	["mil_watchtower", -220.0, 200.0, 0.0, true, "military"], ["mil_watchtower", -130.0, 200.0, 0.0, true, "military"],
	
	["sea_torii", -135.0, -183.0, 0.45, false], ["sea_ferris_wheel", 286.0, -166.0, 3.0, false],
	["sea_lighthouse", -170.0, -187.0, 3.5, true], ["sea_beach_set", 40.0, -187.0, 3.0, false], ["sea_beach_set", -10.0, -187.0, 3.0, false],
	["sea_restaurant_pavilion", 139.0, -174.0, 1.0, false],   # SEA2, Hotaru v1.1.1 (20 x 12 m: stalls at x 130/138/146 removed, they stood inside it)
	["sea_night_stall", 154.0, -172.0, 1.0, false], ["sea_night_stall", 162.0, -172.0, 1.0, false],
	["air_terminal", 320.0, 131.0, 0.0, true, "airport"], ["air_hangar", 234.24, 129.81, 0.0, true, "airport", 180.0],
	["air_hangar2", 412.04, 129.81, 0.0, true, "airport", 180.0], ["air_control_tower", 320.0, 96.0, 0.0, true, "airport"],
	["sea_pier_40m", -80.0, -205.0, 0.0, false], ["sea_pier_40m", -80.0, -245.0, 0.0, false]]
const RoadFx = preload("res://world/roadfx.gd")
var core: Array
const CORE_CUT := [-112.0, 240.0, -186.0, 14.0]   # the playable town after the east extension (x 112..240, z -186..14): the far field leaves that ground, roads and lots to the district
const PLAY_MASK := [-112.0, 240.0, -186.0, 14.0]
var all_roads: Array = []

func build() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	core = d.core_rect
	var ext: Dictionary = d.extent
	_ground(d)
	_far_ring()
	var chunks := {}
	all_roads = d.roads
	for r in d.roads: _road(chunks, r, float(d.road_w), float(d.sidewalk))
	for l in d.lots:
		if _in_play(l): continue   # the east extension takes this ground over from the far field
		_lot(chunks, l)
	_alleys(chunks)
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
		if String(g.name).contains("_inf3"): g.visibility_range_end = minf(g.visibility_range_end, INF3_MAX_RANGE)   # 1.6k-tri kits: cap the range on High/Ultra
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
	var frects: Array = preload("res://world/rail.gd").slab_rects([ex.x[0], ex.x[1], -190.0, ex.z[1]])
	for fr in frects: _flat("FarGround", fr[0], fr[1], fr[2], fr[3], -0.04, gm)
	_beach(ex.x[0], ex.x[1], ex.z[0], sm)
	_sea(ex.x[0] - 60.0, ex.x[1] + 60.0, ex.z[0] - 60.0, -190.0)   # 60 m past the map edge on the non-shore sides, so the foam only shows along the beach
	var body := StaticBody3D.new(); body.name = "FarGroundBody"
	body.position = Vector3(0, -0.55, 0); add_child(body)
	for fr in frects:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
		bs.size = Vector3(fr[1] - fr[0], 1, fr[3] - fr[2]); cs.shape = bs
		cs.position = Vector3((fr[0] + fr[1]) / 2.0, 0, (fr[2] + fr[3]) / 2.0); body.add_child(cs)
	# invisible sea wall, open where the pier (x -84..-76, z -267..-185) crosses it, plus a stop at the pier's far end
	var wall := StaticBody3D.new(); wall.name = "SeaWall"; add_child(wall)
	for seg in [[ex.x[0], -84.0, -190.0, 2.0], [-76.0, ex.x[1], -190.0, 2.0], [-84.0, -76.0, -267.0, 2.0]]:
		var wc := CollisionShape3D.new(); var wb := BoxShape3D.new(); wb.size = Vector3(seg[1] - seg[0], 6, seg[3]); wc.shape = wb
		wc.position = Vector3((seg[0] + seg[1]) / 2.0, 3, seg[2]); wall.add_child(wc)

# Hotaru water v1: the sea strip as one mesh (one draw, as the old flat plane). Vertex colour R = depth: 0 at the beach (z = z1), 1 from 10 m out.
# Rows are denser near the shore for the gradient and foam; columns every 8 m for the small swell. Full shader at High, lite shader below.
var sea_mi: MeshInstance3D
func _sea(x0: float, x1: float, z0: float, z1: float) -> void:
	var rows := [0.0, 1.5, 3.0, 4.5, 6.0, 8.0, 10.0, 16.0, 30.0, 60.0, z1 - z0]
	var nx := int(ceil((x1 - x0) / 8.0)); var dx := (x1 - x0) / nx
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	for r in rows.size() - 1:
		if rows[r] >= z1 - z0: break
		var da: float = minf(float(rows[r]) / 10.0, 1.0); var db: float = minf(float(rows[r + 1]) / 10.0, 1.0)
		var za: float = z1 - float(rows[r]); var zb: float = z1 - minf(float(rows[r + 1]), z1 - z0)
		for i in nx:
			var xa: float = x0 + i * dx; var xb: float = xa + dx
			for q in [[xa, zb, db], [xb, zb, db], [xb, za, da], [xa, zb, db], [xb, za, da], [xa, za, da]]:   # clockwise seen from above
				st.set_color(Color(q[2], 0, 0, 0.5)); st.add_vertex(Vector3(q[0], -0.35, q[1]))
	sea_mi = MeshInstance3D.new(); sea_mi.name = "Sea"; sea_mi.mesh = st.commit()
	sea_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(sea_mi)
	Quality.changed.connect(apply_water); apply_water()

func apply_water() -> void:
	if sea_mi == null: return
	var full: bool = String(Quality.cfg().get("water", "lite")) == "full"
	sea_mi.material_override = load("res://water/materials/water_full.tres" if full else "res://water/materials/water_lite.tres")
	if full: (sea_mi.material_override as ShaderMaterial).set_shader_parameter("foam_layer2", bool(Quality.cfg().get("water_foam2", false)))

# beach strip plus a sand seabed 3 m down under the sea (the water is transparent near the shore), one mesh = one draw
func _beach(x0: float, x1: float, zmin: float, mat: Material) -> void:
	var mi := MeshInstance3D.new(); mi.name = "Beach"
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	for q in [[x0, x1, -190.0, -184.0, -0.03], [x0 - 60.0, x1 + 60.0, zmin - 60.0, -190.0, -3.0]]:
		var a := Vector3(q[0], q[4], q[2]); var b := Vector3(q[1], q[4], q[2]); var c := Vector3(q[1], q[4], q[3]); var d := Vector3(q[0], q[4], q[3])
		for v in [a, b, c, a, c, d]: st.add_vertex(v)
	mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _flat(nm: String, x0: float, x1: float, z0: float, z1: float, y: float, mat: Material) -> void:
	var mi := MeshInstance3D.new(); mi.name = nm
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	var a := Vector3(x0, y, z0); var b := Vector3(x1, y, z0); var c := Vector3(x1, y, z1); var d := Vector3(x0, y, z1)
	for v in [a, b, c, a, c, d]: st.add_vertex(v)
	mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _road(chunks: Dictionary, r: Dictionary, w: float, sw: float) -> void:
	if r.has("w"): w = float(r.w)   # per-road width (highway 24 m)
	var h := w / 2.0
	var segs := [Vector2(minf(r.a, r.b), maxf(r.a, r.b))]
	var along_x: bool = r.axis == "x"
	# cut the part that lies inside the v4 core so the core roads stay untouched
	var cut: Array = CORE_CUT  # the core's real drawn footprint (its roads end at x +-112, z -112 and 6), not the whole core rect
	var lo: float = cut[2] if along_x else cut[0]; var hi: float = cut[3] if along_x else cut[1]
	if r.c + h > lo and r.c - h < hi:
		var cl: float = cut[0] if along_x else cut[2]; var ch: float = cut[1] if along_x else cut[3]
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
				if absf(r.c - 100.0) < 0.1:   # Av5: the pavement under the sidewalks must not cover the underpass stair openings (it hid the stairs from above as a flat beige sheet)
					var cur: float = p
					for xr in [Vector2(-18.8, -11.9), Vector2(11.9, 18.8)]:
						if xr.y <= cur or xr.x >= q: continue
						if xr.x > cur: _quad(c, cur, xr.x, r.c - h - sw, r.c + h + sw, 0.015, Color(0.84, 0.81, 0.75))
						var a0: float = maxf(xr.x, cur); var a1: float = minf(xr.y, q)
						_quad(c, a0, a1, r.c - h - sw, 107.75, 0.015, Color(0.84, 0.81, 0.75)); _quad(c, a0, a1, 110.25, r.c + h + sw, 0.015, Color(0.84, 0.81, 0.75))
						cur = a1
					if cur < q: _quad(c, cur, q, r.c - h - sw, r.c + h + sw, 0.015, Color(0.84, 0.81, 0.75))
				else:
					_quad(c, p, q, r.c - h - sw, r.c + h + sw, 0.015, Color(0.84, 0.81, 0.75))
				_curbs(c, true, r.c, p, q, h, sw)
				_quad(c, p, q, r.c - h, r.c + h, 0.03, Color(0.46, 0.45, 0.48))
			else:
				_quad(c, r.c - h - sw, r.c + h + sw, p, q, 0.015, Color(0.84, 0.81, 0.75))
				_curbs(c, false, r.c, p, q, h, sw)
				_quad(c, r.c - h, r.c + h, p, q, 0.03, Color(0.46, 0.45, 0.48))
			_dashes(c, r, p, q, h)
			p = q

# raised sidewalks on far-field roads (Hotaru v3 numbers, same as the core): 5.4 m wide, 0.35 m high, 0.4 m curb strip 0.5 m high at the road edge.
# Cut where another road crosses so cross streets stay open. Mesh in the chunk mesh, one box collider per piece (player steps up 0.35 m).
const WALK_COL := Color(0.80, 0.76, 0.72)
const CURB_COL := Color(0.72, 0.70, 0.68)
# The frontage apron in front of an east town house: the pavement's own height, and deep enough to cross the lot's
# 1.586 m setback plus a metre of forecourt.
const APRON_H := 0.35
const APRON_DEPTH := 2.6
const APRON_W := 7.4
# THE PORCH. A slab flush with the lot's own room floor, laid on the apron in front of the door, so the surface a
# foot meets at the join is the floor itself and the only step is apron -> porch, out in the open where the step
# logic looks. Measured 1 Jan on 5f7c0a1: every kit-4 door has the same surface sequence - apron 0.3500, a 0.1998
# recess 0.12 m deep, room floor 0.5000 - and a walk shows the body bridges the recess and takes a 0.1434 step, so
# this is a quality fix, not a repair of a door nobody could enter.
# The two sizes are set by the body, not chosen: the aperture admits a crossing within 0.470 m of the door point and
# the capsule radius is 0.2679, so the support width is 2 * (0.470 + 0.2679) = 1.4758, taken as 1.50; and the
# capsule is 0.5358 across, so a porch shallower than that can be bridged and cannot be relied on as a standing
# surface, taken as 0.60.
const PORCH_W := 1.50
const PORCH_D := 0.60
# THE FLOOR THE PORCH MEETS, PER KIT, room-local and measured - not a district constant. Kit 4's room floor is
# 0.2600 local (probe_prof.gd, 1 Jan) and every ET lot is lifted by 0.2400 (main.gd's _build_seamless_room), so its
# porch top is 0.5000. A kit with no measured floor gets no porch and says so: a porch at a guessed height would be
# worse than the recess it is meant to remove.
const ET_ROOM_FLOOR_LOCAL := {4: 0.2600}
const ET_ROOM_LIFT := 0.2400
func _curbs(c: Dictionary, along_x: bool, rc: float, p: float, q: float, h: float, sw: float) -> void:
	var base := []
	for o in all_roads:
		if (o.axis == "x") == along_x: continue
		var lo: float = minf(o.a, o.b) - h; var hi: float = maxf(o.a, o.b) + h
		if rc < lo or rc > hi: continue
		base.append(Vector2(o.c - h, o.c + h))
	for side in [-1.0, 1.0]:
		var holes: Array = base.duplicate()
		holes.append_array(RoadFx.fillet_holes(along_x, rc, side))
		for ln in RoadFx.LANES:  # 9 m lane mouths cut the sidewalk they meet
			var band0: float = rc + side * (h + 0.4); var band1: float = rc + side * (h + sw)
			var l0: float = ln[1] if along_x else ln[0] - 4.5
			var l1: float = ln[2] if along_x else ln[0] + 4.5
			var z0: float = minf(band0, band1); var z1: float = maxf(band0, band1)
			if along_x and ln[1] < z1 and ln[2] > z0: holes.append(Vector2(ln[0] - 4.5, ln[0] + 4.5))
		if along_x and absf(rc - 100.0) < 0.1 and side > 0.0: holes.append(Vector2(-18.8, -11.9)); holes.append(Vector2(11.9, 18.8))   # Av5 pedestrian underpass stair openings (south sidewalk)
		if not along_x and absf(rc) < 0.1 and side < 0.0: holes.append(Vector2(14.5, 18.5))   # S2 kiosk v2 shaft (kiosk at -8.3, 18.5) cuts the west sidewalk
		holes.sort_custom(func(a, b): return a.x < b.x)
		var segs := []; var cur := p
		for hl in holes:
			if hl.y <= cur or hl.x >= q: continue
			if hl.x > cur: segs.append(Vector2(cur, minf(hl.x, q)))
			cur = maxf(cur, hl.y)
		if cur < q: segs.append(Vector2(cur, q))
		var a0: float = rc + side * (h + 0.4); var a1: float = rc + side * (h + sw)
		var c0: float = rc + side * h; var c1: float = rc + side * (h + 0.4)
		for sg in segs:
			if sg.y - sg.x < 0.5: continue
			if along_x:
				_boxc(c, sg.x, sg.y, minf(a0, a1), maxf(a0, a1), 0.35, WALK_COL, true); _boxc(c, sg.x, sg.y, minf(c0, c1), maxf(c0, c1), 0.5, CURB_COL, false)
			else:
				_boxc(c, minf(a0, a1), maxf(a0, a1), sg.x, sg.y, 0.35, WALK_COL, true); _boxc(c, minf(c0, c1), maxf(c0, c1), sg.x, sg.y, 0.5, CURB_COL, false)
		if along_x and absf(rc - 100.0) < 0.1 and side > 0.0:   # keep the sidewalk beside the underpass stairs (stair outer walls z 107.75..110.25): no 0.4 m pocket and step
			for xr in [Vector2(-18.8, -11.9), Vector2(11.9, 18.8)]:
				if p > xr.x or q < xr.y: continue
				_boxc(c, xr.x, xr.y, minf(a0, a1), 107.75, 0.35, WALK_COL, true); _boxc(c, xr.x, xr.y, 110.25, maxf(a0, a1), 0.35, WALK_COL, true)
				_boxc(c, xr.x, xr.y, minf(c0, c1), maxf(c0, c1), 0.5, CURB_COL, false)   # curb strip stays continuous
		if not along_x and absf(rc) < 0.1 and side < 0.0 and p < 18.5 and q > 14.5:   # sidewalk beside the S2 kiosk shaft: keep the part west of the shaft (x -12.3..-9.5)
			_boxc(c, minf(a0, a1), -9.5, maxf(p, 14.5), minf(q, 18.5), 0.35, WALK_COL, true)

func _boxc(c: Dictionary, x0: float, x1: float, z0: float, z1: float, hgt: float, col: Color, collide: bool) -> void:
	var st: SurfaceTool = c.st; var o: Vector3 = c.origin
	var v := []
	for y in [0.0, hgt]:
		for pt in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]: v.append(Vector3(pt.x, y, pt.y) - o)
	for f in [[0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7], [4,5,6,7]]:
		var a: Vector3 = v[f[0]]; var b: Vector3 = v[f[1]]; var d: Vector3 = v[f[2]]
		st.set_color(col * (1.0 if f[0] == 4 else 0.85)); st.set_normal((b - a).cross(d - b).normalized())
		for k in [0, 1, 2, 0, 2, 3]: st.add_vertex(v[f[k]])
	if collide:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(x1 - x0, hgt, z1 - z0); cs.shape = bs
		cs.position = Vector3((x0 + x1) / 2.0, hgt / 2.0, (z0 + z1) / 2.0) - o; (c.body as StaticBody3D).add_child(cs)

func _in_play(l: Array) -> bool:
	return not (l[3] <= PLAY_MASK[0] or l[2] >= PLAY_MASK[1] or l[5] <= PLAY_MASK[2] or l[4] >= PLAY_MASK[3])

func _lot(chunks: Dictionary, l: Array) -> void:
	var dist: String = l[1]
	if (dist.begins_with("Old town") or dist.begins_with("East town") or dist == "Informal village") and l.size() > 7:
		_house(chunks, l); return
	if dist == "Hotel district" or dist == "Corporate / business" or dist == "Military facility" or dist == "Prison" or dist == "Airport" or dist == "Hills / onsen": return  # Hotaru models stand on these plots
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

# A HOUSE COLLIDES WITH ITS DRAWN SHELL, NOT WITH ITS LOT. The old box was the lot: 7 x 6 x 8 centred on the lot, which
# stands 1.586 m in front of an east town facade and 0.583 m proud of the side walls, so a player walking to a door was
# stopped in mid air 1.586 m short of it and the walk-in threshold (main.gd:515, WALK_IN_R 0.75) could never be reached.
# Every face below is measured on the kit's own glb: vertical faces at body height (lowest vertex y 0.19..2.00, so the
# base plate at y 0..0.20 and the roof are out), grouped by plane, taking the outermost plane that is drawn, except
# where the outermost thing is a canopy - an element with nothing to the ground under it - which is left out so a player
# can walk under it. x0, x1, z0, z1 in the kit's own frame. et:2 and et:5 are the shop kits and keep their 0.65 m push
# back, which is already in xf.origin.
# THE APERTURE IN A HOUSE'S OWN BOX. A single solid box across the front of an east town house means the door is a
# painted door on a solid wall: measured 27 Dec, a ray through the doorway at (304.46, 1.20, -11.0) hit the house box at
# z -13.062, 24 mm in front of the door plane, and the body stood on the apron at pavement height with the lift count at
# zero and inside_kind empty after 500 frames. The numbers are the measured aperture from
# todo-01MAS2Z3FNS96NAPT50P2161X2 - 1.0200 wide, head 2.1999 - and the sill is the room's own floor at 0.500, so the
# front of the box becomes two panels, a lintel and a sill around the opening instead of one slab.
const ET_APERTURE_W := 1.0200
const ET_APERTURE_HEAD := 2.1999
const ET_SILL_Y := 0.500
const ET_DOORWAY_DEPTH := 0.900   # deep enough for the capsule (r 0.268) to stand on the sill with the body box behind it
const HOUSE_BOX := {
	"et:0": [-3.0810, 3.0810, -2.4380, 3.5350],
	"et:1": [-3.0810, 3.0810, -2.4380, 3.5350],
	"et:3": [-3.0810, 3.0810, -2.4380, 3.5350],
	"et:4": [-3.0810, 3.0810, -2.4380, 3.5350],
	"et:2": [-3.1250, 3.1250, -3.5200, 2.6250],
	"et:5": [-3.1250, 3.1250, -3.5200, 2.6250],
	"ot:0": [-2.9680, 2.9730, -2.5340, 2.5850],
	"ot:1": [-2.9680, 2.9730, -2.5340, 2.5850],
	"ot:2": [-2.9680, 2.9730, -2.5340, 2.5850],
	"ot:3": [-2.9680, 2.9730, -2.5340, 2.5850],
	"ot:4": [-2.9680, 2.9730, -2.5340, 2.5850],
	"ot:5": [-2.9680, 2.9730, -2.5340, 2.5850],
}
# THE LOW FRONT WALL, its own box on the same body. Every old town kit carries one: 0.5000 tall, 0.1000 thick, 6.5200
# long, 1.3160 in front of the facade, continuous with no gate, so it is a closed drawn volume and not a canopy. It is
# wider than the house (6.5200 against 5.9410), so one box cannot hold it and the body without standing 0.2900 proud of
# the sides. x0, x1, z0, z1, y0, y1 in the kit's own frame.
const HOUSE_FRONT_WALL := {
	"ot:0": [-3.2600, 3.2600, -3.9500, -3.8500, 0.2000, 0.7000],
	"ot:1": [-3.2600, 3.2600, -3.9500, -3.8500, 0.2000, 0.7000],
	"ot:2": [-3.2600, 3.2600, -3.9500, -3.8500, 0.2000, 0.7000],
	"ot:3": [-3.2600, 3.2600, -3.9500, -3.8500, 0.2000, 0.7000],
	"ot:4": [-3.2600, 3.2600, -3.9500, -3.8500, 0.2000, 0.7000],
	"ot:5": [-3.2600, 3.2600, -3.9500, -3.8500, 0.2000, 0.7000],
}
# WHICH COLLISION SHAPE BELONGS TO WHICH LOT. A seamless room is built where the shell already stands, and the far
# field's solid box for that house is still there when it does: it closes the doorway from the inside, so the body
# cannot walk in at all. shell_at() hides the drawn instance; this is the same match for the thing that stops the
# player. Keyed by the lot's own origin in millimetres, the datum the seamless door entry already carries.
var house_solids := {}
func _lot_key(org: Vector3) -> Vector2i:
	return Vector2i(roundi(org.x * 1000.0), roundi(org.z * 1000.0))
func _lot_shape_add(org: Vector3, cs: CollisionShape3D) -> void:
	var k := _lot_key(org)
	if not house_solids.has(k): house_solids[k] = []
	(house_solids[k] as Array).append(cs)
# OFF FOR THE LOT THE BODY IS STANDING IN, ON AGAIN ON THE WAY OUT, so the street keeps no hole. Matched by lot origin
# rather than by index, like shell_at(). Returns false when the lot has no box of its own, which is what the caller
# prints instead of assuming it worked.
func shell_solid_at(org: Vector3, solid: bool) -> bool:
	var k := _lot_key(org)
	if not house_solids.has(k): return false
	for cs in house_solids[k]:
		if cs != null and is_instance_valid(cs): (cs as CollisionShape3D).disabled = not solid
	return true

# Design's wall file for a kit, as [x0,x1,y0,y1,z0,z1] arrays in the shell's own local space, or empty when there is
# no file. The file carries centre and full size; the caller wants the six faces, so the conversion happens once here
# and the numbers the probe prints are the faces it actually built.
func _et_walls(kit: int) -> Array:
	if _et_wall_cache.has(kit): return _et_wall_cache[kit]
	var out: Array = []
	if ET_WALLS.has(kit):
		var f := FileAccess.open(ET_INT_DIR + String(ET_WALLS[kit]) + ".json", FileAccess.READ)
		if f == null:
			print("east town house %d: wall file %s is missing, so the derived ring is built instead of the walls" % [kit, String(ET_WALLS[kit])])
		else:
			var j = JSON.parse_string(f.get_as_text())
			# THE FILE IS KEYED BY THE HOUSE, NOT BY ITS OWN FILENAME: design's key is "et_house_1_sand_shed" while the
			# file is et_house_1_sand_shed_walls_v1.json. Looking the filename up as a key found nothing, and the
			# loader reported "parsed but holds no boxes" while the boxes were right there. So try the house name,
			# then the file's only key, and print which one was used.
			var d: Dictionary = {}
			if j is Dictionary:
				var hk: String = String(ET_HOUSES[kit]) if kit < ET_HOUSES.size() else ""
				if hk != "" and j.has(hk) and j[hk] is Dictionary:
					d = j[hk]
				else:
					for kk in j.keys():
						if j[kk] is Dictionary and (j[kk] as Dictionary).has("boxes"):
							d = j[kk]; break
			if not d.is_empty():
				print("east town house %d: walls from design's %s" % [kit, String(ET_WALLS[kit])])
			for b in d.get("boxes", []):
				var c: Array = b["center"]; var sz: Array = b["size"]
				out.append([float(c[0]) - float(sz[0]) * 0.5, float(c[0]) + float(sz[0]) * 0.5,
					float(c[1]) - float(sz[1]) * 0.5, float(c[1]) + float(sz[1]) * 0.5,
					float(c[2]) - float(sz[2]) * 0.5, float(c[2]) + float(sz[2]) * 0.5])
			if out.is_empty():
				print("east town house %d: wall file %s parsed but holds no boxes, so the derived ring is built instead" % [kit, String(ET_WALLS[kit])])
	_et_wall_cache[kit] = out
	return out

func _house_piece(body: StaticBody3D, corigin: Vector3, rot: Basis, org: Vector3, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	if x1 - x0 < 0.001 or y1 - y0 < 0.001 or z1 - z0 < 0.001: return
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(x1 - x0, y1 - y0, z1 - z0)
	cs.shape = bs
	var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	cs.transform = Transform3D(rot, org + rot * mid - corigin)
	body.add_child(cs)
	_lot_shape_add(org, cs)

func _house_box(body: StaticBody3D, corigin: Vector3, xf: Transform3D, yaw: float, key: String) -> void:
	var b: Array = HOUSE_BOX.get(key, [])
	if b.is_empty():
		var cs0 := CollisionShape3D.new(); var bs0 := BoxShape3D.new(); bs0.size = Vector3(7, 6, 8); cs0.shape = bs0
		cs0.position = Vector3(xf.origin.x, 2.5, xf.origin.z) - corigin; body.add_child(cs0)
		_lot_shape_add(xf.origin, cs0); return
	var rot := Basis(Vector3.UP, yaw)
	# AN EAST TOWN HOUSE WITH A ROOM GETS A DOORWAY IN ITS BOX. Everything else keeps the single measured slab.
	var kit := int(key.get_slice(":", 1))
	if key.begins_with("et:") and ET_INT.has(kit) and _et_open(kit):
		var dx: float = float(ET_DOOR_X[kit])
		var bx0: float = float(b[0]); var bx1: float = float(b[1])
		var bz0: float = float(b[2]); var bz1: float = float(b[3])
		var half: float = ET_APERTURE_W * 0.5
		var zf: float = bz0 + ET_DOORWAY_DEPTH
		# THE BODY WAS A SOLID BLOCK, AND A SOLID BLOCK CANNOT HOLD A ROOM. It was right while there was nothing
		# inside a house; with a room standing in the lot it fills the room, and the player who walks through the
		# doorway ends up inside a collider. So the box becomes a ring, and the front keeps the pieces below, which
		# already have the doorway open.
		var walls := _et_walls(kit)
		var top: float = float(ET_SHELL_TOP.get(kit, 5.5))
		if not walls.is_empty():
			# DESIGN'S MEASURED WALLS. Kit 0 only, and the front is deliberately absent from the file because the
			# front collision already carries the open doorway. top comes from the file's own Y top.
			for w in walls:
				_house_piece(body, corigin, rot, xf.origin, float(w[0]), float(w[1]), float(w[2]), float(w[3]), float(w[4]), float(w[5]))
			top = float((walls[0] as Array)[3])
		else:
			# THE DERIVED RING. Not a wall: a box around HOUSE_BOX, which is the district's box and not the shell's
			# face. It stops a body leaving the building and it does not claim to match the wall it stands behind.
			_house_piece(body, corigin, rot, xf.origin, bx0, bx0 + ET_WALL_T, -0.5, top, bz0, bz1)          # west
			_house_piece(body, corigin, rot, xf.origin, bx1 - ET_WALL_T, bx1, -0.5, top, bz0, bz1)          # east
			_house_piece(body, corigin, rot, xf.origin, bx0, bx1, -0.5, top, bz1 - ET_WALL_T, bz1)          # rear
		_house_piece(body, corigin, rot, xf.origin, bx0, dx - half, -0.5, top, bz0, zf)                  # front wall, left of the opening
		_house_piece(body, corigin, rot, xf.origin, dx + half, bx1, -0.5, top, bz0, zf)                  # front wall, right of it
		_house_piece(body, corigin, rot, xf.origin, dx - half, dx + half, ET_APERTURE_HEAD, top, bz0, zf) # lintel
		_house_piece(body, corigin, rot, xf.origin, dx - half, dx + half, -0.5, ET_SILL_Y, bz0, zf)       # sill, the room's floor
		stats.doorways += 1
		return
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(float(b[1]) - float(b[0]), 6.0, float(b[3]) - float(b[2])); cs.shape = bs
	var mid := Vector3((float(b[0]) + float(b[1])) * 0.5, 2.5, (float(b[2]) + float(b[3])) * 0.5)
	cs.transform = Transform3D(rot, xf.origin + rot * mid - corigin); body.add_child(cs)
	_lot_shape_add(xf.origin, cs)
	var f: Array = HOUSE_FRONT_WALL.get(key, [])
	if f.is_empty(): return
	var cs2 := CollisionShape3D.new(); var bs2 := BoxShape3D.new()
	bs2.size = Vector3(float(f[1]) - float(f[0]), float(f[5]) - float(f[4]), float(f[3]) - float(f[2])); cs2.shape = bs2
	var fmid := Vector3((float(f[0]) + float(f[1])) * 0.5, (float(f[4]) + float(f[5])) * 0.5, (float(f[2]) + float(f[3])) * 0.5)
	cs2.transform = Transform3D(rot, xf.origin + rot * fmid - corigin); body.add_child(cs2)
	_lot_shape_add(xf.origin, cs2)

var _inf_v3_cache = null
func _inf_v3() -> Dictionary:
	if _inf_v3_cache == null:
		_inf_v3_cache = {"names": [], "lots": {}}
		var f := FileAccess.open("res://data/informal_v3.json", FileAccess.READ)
		if f != null:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary: _inf_v3_cache = j
	return _inf_v3_cache.lots
var lantern_xf: Array = []        # wall lanterns for NightLights (built from the house lots)
var inf_enter_doors: Array = []   # doors of the enterable informal kits: {kind, label, p, ret}
var _inf_busy := false
var _inf_last_pp := Vector3(1e9, 0, 1e9)
var inf_leaf: Array = []          # [MultiMesh, base transforms, open fraction per leaf]: door leaves slide by editing their instance transform (0 extra nodes)
func inf_specs() -> Dictionary: _inf_v3(); return _inf_v3_cache.get("specs", {})
func inf_colliders() -> Dictionary: _inf_v3(); return _inf_v3_cache.get("colliders", {})
var house_xf := {}   # chunk key -> "kit:variant" -> Array[[Transform3D, Color]]
func _house(chunks: Dictionary, l: Array) -> void:
	var cx: float = (l[2] + l[3]) / 2.0; var cz: float = (l[4] + l[5]) / 2.0
	var informal: bool = l[1] == "Informal village"
	var k := Vector2i(int(floor(cx / CHUNK)), int(floor(cz / CHUNK)))
	var jit := float(hash(str(l[0])) % 1000) / 1000.0
	var yaw := deg_to_rad(float(l[7]))
	var front0 := is_equal_approx(float(l[7]), 0.0)
	var xf: Transform3D; var key: String
	if informal:
		# lot is 5.1-6.4 x 6-7 m; kits are 5.8-7.7 x 7.2-8.5 m with balconies, so squeeze the kit to the lot (never above 1.0)
		var iv: Array = _inf_v3().get(str(l[0]), [])
		if iv.size() == 4:
			# Hotaru residential v3.1 kits (549/549): exact placement and yaw from her rows, no squeeze
			xf = Transform3D(Basis(Vector3.UP, deg_to_rad(float(iv[3]))), Vector3(float(iv[1]), 0, float(iv[2]))); key = "inf3:%d" % int(iv[0])
			k = Vector2i(1000 + int(floor(float(iv[1]) / INF3_CELL)), 1000 + int(floor(float(iv[2]) / INF3_CELL)))
			var ent: Dictionary = _inf_v3_cache.get("enter", {})
			if ent.has(str(int(iv[0]))):
				var dl: Array = _inf_v3_cache.door_local[str(int(iv[0]))]
				var dw: Vector3 = xf * Vector3(dl[0], dl[1], dl[2])
				var sp: Dictionary = _inf_v3_cache.specs[ent[str(int(iv[0]))]]
				var fr: Vector3 = xf.basis * Vector3(0, 0, -1)
				inf_enter_doors.append({"kind": sp.kind, "label": sp.label, "p": [dw.x, 0.0, dw.z], "side": 1, "ret": [dw.x + fr.x * 1.9, 0.0, dw.z + fr.z * 1.9]})
				if not house_xf.has(k): house_xf[k] = {}
				if not house_xf[k].has("inf3leaf:0"): house_xf[k]["inf3leaf:0"] = []
				house_xf[k]["inf3leaf:0"].append([Transform3D(xf.basis, dw), Color(1, 1, 1)])
		else:
			var sc := Vector3(clampf((l[3] - l[2]) / 6.0, 0.85, 1.0), 1.0, clampf((l[5] - l[4]) / 6.8, 0.85, 1.0))
			xf = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(sc), Vector3(cx, 0, cz))
			key = "inf:%d" % int(hash(str(l[0]) + "v") % 8)
	else:
		# Old town uses Hotaru's v3 fit kits (6.9 x 7.9 m, centred), no shift. East town: see below.
		# Old town keeps its hash: those kits are interchangeable fit shells with no interior, so which one a lot gets
		# changes nothing a player can walk into. East town is the opposite, so its kit comes from ET_KIT_BY_LOT.
		var ekit: int = int(hash(str(l[0]) + "v") % 6)
		if l[1].begins_with("East"):
			ekit = _et_kit(String(l[0]))
		key = ("et:%d" if l[1].begins_with("East") else "ot:%d") % ekit
		# EAST TOWN v2.1 shells are lot-sized (7.000 x 8.000, measured from the GLBs), so the 0.65 m push-back that the
		# old 9.3 m deep model needed is gone for the four fit kits. The two shop kits (2 and 5) are still the old model,
		# so they keep it until her shop shells arrive.
		var shift := 0.0 if not l[1].begins_with("East") else (0.65 if (key == "et:2" or key == "et:5") else 0.0)
		xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(cx, 0, cz + shift))
		# EAST TOWN INTERIORS: the four fit kits have an authored interior, so each of their houses gets a door trigger.
		# The interior sits inside the shell at zero offset and no yaw - proven by her own placement row, whose stair tip
		# lands 2.144 m past the lot line and matches the model at zero offset exactly.
		var ekk := int(key.get_slice(":", 1))
		if l[1].begins_with("East") and ET_INT.has(ekk) and _et_open(ekk):
			var edw: Vector3 = xf * Vector3(float(ET_DOOR_X[ekk]), 0.0, _et_wall_face(ekk))
			var efr: Vector3 = xf.basis * Vector3(0, 0, -1)
			et_enter_doors.append({"kind": ET_INT[ekk], "label": "east town house",
				"p": [edw.x, 0.0, edw.z], "side": 1 if efr.x >= 0.0 else -1,
				"ret": [edw.x + efr.x * 1.9, 0.0, edw.z + efr.z * 1.9],
				# THE LOT ITSELF, so a room can be built where the shell already stands. The room's origin is the
				# shell's origin and its yaw is the lot's: zero offset, measured, not assumed.
				"org": [xf.origin.x, 0.0, xf.origin.z], "yaw": yaw})
			# THE FRONTAGE APRON. The lot's frontage stood on the far field's bare ground at -0.050 while the house
			# threshold is 0.500: a 0.55 m rise against a 0.446 m outdoor step, so no player could walk into an east
			# town house at all. Measured 27 Dec: feet y -0.050 at the door, 0.29 m from the door centre, inside_kind
			# still empty after 400 frames of walking. The apron lays the frontage at the pavement's own 0.350, which
			# makes the threshold a 0.15 m step and the bare ground up to the apron 0.40 m - under the cap and the same
			# height as a kerb. It is built only where the front direction is axis-aligned, so the box is the shape the
			# box says it is; a rotated lot is skipped and says so rather than getting a wrong rectangle.
			if absf(efr.x) < 0.01 or absf(efr.z) < 0.01:
				var cen: Vector3 = edw + efr * (APRON_DEPTH * 0.5)
				var tan := Vector3(-efr.z, 0.0, efr.x)
				var aw: float = APRON_W * 0.5
				var ad: float = APRON_DEPTH * 0.5
				var ax0: float = cen.x - absf(efr.x) * ad - absf(tan.x) * aw
				var ax1: float = cen.x + absf(efr.x) * ad + absf(tan.x) * aw
				var az0: float = cen.z - absf(efr.z) * ad - absf(tan.z) * aw
				var az1: float = cen.z + absf(efr.z) * ad + absf(tan.z) * aw
				_boxc(_chunk(chunks, cen.x, cen.z), ax0, ax1, az0, az1, APRON_H, WALK_COL, true)
				stats.aprons += 1
				# THE PORCH, on the apron's own rect maths: same axes, same axis-aligned guard, the door point as its
				# inner edge. It runs from the door point outward PORCH_D and is PORCH_W wide across the frontage.
				if ET_ROOM_FLOOR_LOCAL.has(ekk):
					var ptop: float = ET_ROOM_LIFT + float(ET_ROOM_FLOOR_LOCAL[ekk])
					# THE REVEAL IS PART OF THE JOIN. The door point stands on the wall's OUTER face (-2.4140 on kit 4)
					# and the room floor begins at its INNER face (-2.2670), so the 0.1470 between them is the reveal the
					# recess was measured in. A porch that started at the door point would leave that reveal exposed -
					# measured 1 Jan: porch 0.5000, then the 0.1998 recess, then the floor, i.e. a 0.30 drop and a 0.30
					# rise inside the doorway, worse than before. So the slab runs from the wall's inner face outward:
					# flush with the room floor at the join, and the only step left is apron -> porch, outside.
					var reveal: float = maxf(0.0, float(_et_front_inner(ekk)) - float(_et_wall_face(ekk)))
					var pcen: Vector3 = edw + efr * ((PORCH_D - reveal) * 0.5)
					var pw: float = PORCH_W * 0.5
					var pd: float = (PORCH_D + reveal) * 0.5
					var px0: float = pcen.x - absf(efr.x) * pd - absf(tan.x) * pw
					var px1: float = pcen.x + absf(efr.x) * pd + absf(tan.x) * pw
					var pz0: float = pcen.z - absf(efr.z) * pd - absf(tan.z) * pw
					var pz1: float = pcen.z + absf(efr.z) * pd + absf(tan.z) * pw
					_boxc(_chunk(chunks, pcen.x, pcen.z), px0, px1, pz0, pz1, ptop, WALK_COL, true)
					stats["porches"] = int(stats.get("porches", 0)) + 1
					print("FARFIELD: lot %s kit %d porch top %.4f (room floor local %.4f + lift %.4f), %.2f wide, %.2f from the wall inner face outward (reveal %.4f covered)" % [
						String(l[0]), ekk, ptop, float(ET_ROOM_FLOOR_LOCAL[ekk]), ET_ROOM_LIFT, PORCH_W, PORCH_D, reveal])
				else:
					print("FARFIELD: lot %s kit %d has no measured room floor, no porch - the doorway keeps whatever step it has" % [String(l[0]), ekk])
			else:
				print("FARFIELD: lot %s front is not axis-aligned (%s), no frontage apron" % [String(l[0]), str(efr)])
	if not informal and not (key == "ot:5" or key == "et:4"):   # wall lantern beside the front door of the small old-town and east-town houses (not the tall kits)
		var half_d := 3.95 if not l[1].begins_with("East") else (4.19 if (key == "et:2" or key == "et:5") else 4.0)
		var lx := Basis(Vector3.UP, deg_to_rad(float(l[7])))
		var wall := xf.origin + lx * Vector3(2.55, 1.3, -half_d)
		lantern_xf.append(Transform3D(lx * Basis(Vector3.UP, PI), wall))
	if not house_xf.has(k): house_xf[k] = {}
	if not house_xf[k].has(key): house_xf[k][key] = []
	var t := 0.14 if informal else 0.14
	house_xf[k][key].append([xf, Color(0.86 + jit * t, 0.86 + fmod(jit * 7.0, 1.0) * t, 0.86 + fmod(jit * 13.0, 1.0) * t)])
	var c: Dictionary = _chunk(chunks, cx, cz)
	if informal:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(l[3] - l[2], 5.0, l[5] - l[4]); cs.shape = bs
		cs.position = Vector3(cx, 2.5, cz) - (c.origin as Vector3); (c.body as StaticBody3D).add_child(cs)
	else:
		_house_box(c.body as StaticBody3D, c.origin as Vector3, xf, yaw, key)
	stats.lots += 1

# EAST TOWN INTERIORS (Hotaru). Her collider files are the authority and are read at runtime, not copied into code: boxes
# for walls and furniture, levels_slab_top_y for the floors, walk_surfaces for the stairs. The room builder takes them in
# raw mode, where nothing procedural is added.
# A shell whose openings we had to cut ourselves ships as a derived variant beside her file, so a re-delivery from her
# cannot silently restore the windows and the diff is one line. Only the interior takes it: the far field keeps her own
# glb, where an opening with no glazing would read as a hole from the street.
const ET_SHELL_VARIANT := {1: "et_house_2_brick_dormer_piercap", 3: "et_house_4_green_bungalow_cut"}
# THE SIDE AND REAR WALLS, AND WHERE EACH NUMBER COMES FROM. Design measured kit 0's three walls by X-ray sweep on the
# shell mesh itself (et_house_1_sand_shed_walls_v1.json, 2435 B, sha256 33e18e7c...): west 0.1446 thick, east 0.1446,
# rear 0.1469, all Y 0.2000..6.2000. That file is the wall. The other five kits have no file yet, so they get a ring
# derived from HOUSE_BOX, and the ring is NOT the wall - it is a box around the district's own house box, which sits
# 19.7 mm proud of the visible wall's outer face and 24.0 mm in front of the front face. Measured against design's
# file, the derived ring missed on 8 of 12 faces; the rear matched to 0.2 mm by luck, not by method.
# So: file when it exists, ring when it does not, and the code says which one it built.
const ET_WALLS := {0: "et_house_1_sand_shed_walls_v1", 1: "et_house_2_brick_dormer_walls_v1",
	3: "et_house_4_green_bungalow_cut_walls_v1", 4: "et_house_5_tall_rust_walls_v1"}
# DESIGN SEALED THE SIDE WINDOWS IN THESE FILES ON PURPOSE, WITH APPROXIMATE EDGES. Kit 3's file spans four side
# openings with solid boxes taken at Y 1.3000..2.4000 and Z -1.1500..-0.1500 or +1.1500..+2.2500 - not on the
# sill and head lines. A window nothing can pass through is acceptable behaviour and the windows are not in the
# "player walks into the house" scope, so they stay as they are. They are recorded here so nobody reads them later
# as a bug and "fixes" them into holes.
# THE MESH'S OWN TOP, per kit, read off each shell GLB's POSITION accessor bounds. The ring used to stop at 5.5, which
# left a 0.70 m band at the top of every house with no collider behind the visible wall. "Nothing can reach it" was an
# inference from the room record, not a player measurement, so it does not earn a hole in a collider.
const ET_SHELL_TOP := {0: 7.8146, 1: 8.2541, 2: 7.9000, 3: 4.8146, 4: 11.0144, 5: 6.8000}
const ET_WALL_T := 0.1446   # design's measured side wall; the front's own 0.1468 is 2.2 mm more and is left as measured
var _et_wall_cache := {}
const ET_HOUSES := ["et_house_1_sand_shed", "et_house_2_brick_dormer", "et_house_3_shop_flat", "et_house_4_green_bungalow", "et_house_5_tall_rust", "et_house_6_corner_shop"]
const ET_INT := {0: "et_house_1_int", 1: "et_house_2_int", 2: "et_house_3_int", 3: "et_house_4_int", 4: "et_house_5_int", 5: "et_house_6_int"}
const ET_INT_DIR := "res://data/east_town_v293/"
# WHICH HOUSE A LOT IS, DECIDED AND REVIEWABLE. East town's kit is read from this table, never derived. Four of the six
# kits carry an authored interior, and which kit a lot gets decides which house a player can walk into, so the old
# derivation int(hash("ET0nn" + "v") % 6) was deciding a player-facing fact: on this id series it alternates 0 and 3,
# which built house 1 and house 4 down the whole street, 45 lots each, and never built house 2 or house 5 at all even
# though both have a mesh, a collider file and walk data. Kits 2 and 5 are shop shells with no authored interior, so no
# row assigns them: a lot resolving to one would be a house nobody can enter, which is the bug this table prevents.
# Rows are in lot order and cycle house 1, 2, 4, 5 so that neighbouring lots are different houses: 23, 23, 22, 22.
const ET_KIT_BY_LOT := {
	"ET002": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET003": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET004": 3,   # house 4 (et_house_4_int); was kit 0 from the hash
	"ET005": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET006": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET008": 1,   # house 2 (et_house_2_int); was kit 0 from the hash
	"ET009": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET010": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET011": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET012": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET014": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET015": 4,   # house 5 (et_house_5_int); was kit 0 from the hash
	"ET016": 0,   # house 1 (et_house_1_int); was kit 3 from the hash
	"ET017": 1,   # house 2 (et_house_2_int); was kit 0 from the hash
	"ET018": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET019": 4,   # house 5 (et_house_5_int); was kit 0 from the hash
	"ET020": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET021": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET022": 3,   # house 4 (et_house_4_int); was kit 0 from the hash
	"ET023": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET024": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET025": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET026": 3,   # house 4 (et_house_4_int); was kit 0 from the hash
	"ET027": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET028": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET029": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET030": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET031": 4,   # house 5 (et_house_5_int); was kit 0 from the hash
	"ET032": 0,   # house 1 (et_house_1_int); was kit 3 from the hash
	"ET033": 1,   # house 2 (et_house_2_int); was kit 0 from the hash
	"ET034": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET035": 4,   # house 5 (et_house_5_int); was kit 0 from the hash
	"ET036": 0,   # house 1 (et_house_1_int); was kit 3 from the hash
	"ET037": 1,   # house 2 (et_house_2_int); was kit 0 from the hash
	"ET038": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET039": 4,   # house 5 (et_house_5_int); was kit 0 from the hash
	"ET040": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET041": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET042": 3,   # house 4 (et_house_4_int); was kit 0 from the hash
	"ET043": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET044": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET045": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET046": 3,   # house 4 (et_house_4_int); was kit 0 from the hash
	"ET047": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET048": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET050": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET051": 3,   # house 4 (et_house_4_int); was kit 0 from the hash
	"ET052": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET053": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET054": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET056": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET057": 4,   # house 5 (et_house_5_int); was kit 0 from the hash
	"ET058": 0,   # house 1 (et_house_1_int); was kit 3 from the hash
	"ET059": 1,   # house 2 (et_house_2_int); was kit 0 from the hash
	"ET060": 3,   # house 4 (et_house_4_int); was kit 0 from the hash
	"ET062": 4,   # house 5 (et_house_5_int); was kit 0 from the hash
	"ET063": 0,   # house 1 (et_house_1_int); was kit 3 from the hash
	"ET064": 1,   # house 2 (et_house_2_int); was kit 0 from the hash
	"ET065": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET066": 4,   # house 5 (et_house_5_int); was kit 0 from the hash
	"ET067": 0,   # house 1 (et_house_1_int); was kit 3 from the hash
	"ET068": 1,   # house 2 (et_house_2_int); was kit 0 from the hash
	"ET069": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET070": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET071": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET072": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET073": 3,   # house 4 (et_house_4_int); was kit 0 from the hash
	"ET074": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET075": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET076": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET077": 3,   # house 4 (et_house_4_int); was kit 0 from the hash
	"ET078": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET079": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET080": 1,   # house 2 (et_house_2_int); was kit 0 from the hash
	"ET081": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET082": 4,   # house 5 (et_house_5_int); was kit 0 from the hash
	"ET083": 0,   # house 1 (et_house_1_int); was kit 3 from the hash
	"ET084": 1,   # house 2 (et_house_2_int); was kit 0 from the hash
	"ET085": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET086": 4,   # house 5 (et_house_5_int); was kit 0 from the hash
	"ET087": 0,   # house 1 (et_house_1_int); was kit 3 from the hash
	"ET088": 1,   # house 2 (et_house_2_int); was kit 0 from the hash
	"ET089": 3,   # house 4 (et_house_4_int); was kit 3 from the hash
	"ET090": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET091": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET092": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
	"ET093": 3,   # house 4 (et_house_4_int); was kit 0 from the hash
	"ET094": 4,   # house 5 (et_house_5_int); was kit 3 from the hash
	"ET095": 0,   # house 1 (et_house_1_int); was kit 0 from the hash
	"ET096": 1,   # house 2 (et_house_2_int); was kit 3 from the hash
}

func _et_kit(lot: String) -> int:
	if ET_KIT_BY_LOT.has(lot):
		return int(ET_KIT_BY_LOT[lot])
	push_warning("east town lot " + lot + " has no kit row, so it is house 1; add a row to ET_KIT_BY_LOT")
	return 0
const ET_FRONT_INNER := -2.267   # the shell's front wall, inner face (outer -2.414): where the doorway picture sits
# THE FRONT WALL'S INNER FACE IS PER KIT, and the two shops are not the four houses. Their records put the front
# inner plane at -3.3800 (extent_z starts at -3.4000, the lining face at -3.2500), 1.1130 deeper than the houses.
# One constant for all six would put a shop's door prompt, its spawn distance and its exit rule 1.11 m inside the
# room, which is a door that opens from the middle of the floor.
const ET_FRONT_INNER_SHOPS := -3.3800
const ET_LINING_SHOPS := -3.2500   # the room's own lining face, 0.1500 behind the front edge; the picture plane is 0.0200 behind it
func _et_front_inner(kit: int) -> float:
	return ET_FRONT_INNER_SHOPS if (kit == 2 or kit == 5) else ET_FRONT_INNER
func _et_front_inner_k(k: String) -> float:
	return ET_FRONT_INNER_SHOPS if (k == "et_house_3_int" or k == "et_house_6_int") else ET_FRONT_INNER
# HOW FAR OFF THE DOOR'S CENTRE THE PLAYER MAY STAND AND STILL GET "Go outside". It was 1.2 m for every house,
# which on a 6.2 m shop front spans x 0.85..3.25 and contains the whole pier - walking at the pier ejected the
# player. The door's own half-width plus a 0.05 margin: shops 0.4500 + 0.0500, house 1 0.4200 + 0.0500. Houses
# 2, 4 and 5 keep the old 1.2 until their doors are measured, and that is deliberate, not an oversight.
const ET_DOOR_TOL := {0: 0.4700, 2: 0.5000, 5: 0.5000}
var et_enter_doors: Array = []   # door triggers for the four enterable east town houses: {kind, label, p, side, ret}
var _et_specs := {}
var _et_shut := {}
# A HOUSE OPENS ONLY IF ITS SPAWN IS PROVEN. A door onto a room whose spawn fell back to the old formula is worse than a
# shut door: house 5 on that formula puts the player inside a wall at chest height, 1.16 m up, unable to move at all.
# The reason prints once per house rather than once per lot, because east town has dozens of lots per house.
func _et_open(kit: int) -> bool:
	_et_interior(kit)
	var sp: Dictionary = _et_specs.get(ET_INT[kit], {})
	if bool(sp.get("spawn_proven", false)):
		return true
	if not _et_shut.has(kit):
		_et_shut[kit] = true
		print("east town house %s stays shut: its spawn fell back to the old formula, so no door is built for it. It needs a ground-floor route sample at the door before it can open." % ET_INT[kit])
	return false
func et_specs() -> Dictionary: return _et_specs

# WHERE THE PLAYER STANDS ON ENTERING. Her collider records the walk it measured: a route of samples, each with a leg
# name, a leg type and the slab top it stands on. The spawn is the flat sample at the ground-floor height nearest the
# door in plan, which is her own capsule-clear point by the door, and the player is placed 0.05 m above it.
# THE FALLBACK IS NOT SILENT AND NOT PROVEN. A file with no such sample, or whose nearest one is more than 1.5 m from
# the door, keeps the old formula - door_x, floor + 0.9, front_z + 0.75 - and is marked spawn_proven false, because
# house 5 on that formula puts the player inside a wall at chest height, 1.16 m up, unable to move at all.
# A SPAWN PROOF IS A MEASUREMENT, NOT A LABEL, AND IT IS BOUND TO THE BYTES IT WAS MEASURED ON. A house counts as
# proven when a walk recorded that the player lands on the floor and moves, and when both the collider file and the
# interior mesh still hash to what that walk ran against. New files expire the proof on their own: a reissued collider
# or mesh makes the house unproven until it is walked again, without anyone remembering to come back here.
const ET_SPAWN_PROOF := {
	# WALKED 2026-12-09 IN THE RUNNING WORLD ON THE BYTES INSTALLED IN THIS TREE, one line per house. rest_y is the
	# player's WORLD y, and in every house it is the y her route sample stands on plus the 0.05 m the player's capsule
	# stands above a floor. The local y I first recorded differed from house to house only because each interior node
	# carries its own y offset: -0.597 in house 4, -0.05 in house 2, +0.05 in houses 1 and 5. The surface itself is the
	# one her sample names: house 2 stands on its door landing, walk surface et_house_2_int_walk4 at y 0.16, and houses
	# 1, 4 and 5 stand on the level-0 slab at 0.26.
	# House 4 walked three waypoints end to end, 4.21 m. Houses 1 and 2 moved 1.2 and 1.44 m before my bot lost the
	# route. House 5 moved 0.16 m and stopped against geometry at (1.34, 0.26, -1.83); a flood fill on the same collider
	# reaches 2169 of its 2169 walkable cells from the spawn cell, so the room is open from the door and the stop was
	# the bot's steering.
	# HOUSE 5'S FLAT LEGS, measured on this collider and the mesh beside it: gf 84 samples, minimum 0.3568 at (1.494,
	# 2.190); land 19 samples, minimum 0.1832 at (1.944, -0.450). Thirteen flat samples sit below the 0.2679 capsule,
	# every one of them on land, and 97 samples sit below it counting the stair legs. v39, v40 and v41 read identically
	# sample for sample, so the land leg's 0.1832 is a property of this house's landing and not of the collider cut.
	"et_house_1_int": {"collider": "ba4964a6e1b72d59031fa22d365e2569e903d872bc2aeccd9306a0b8f9fa36fe",
		"mesh": "4699eba1fc43088c9e908dea22c006e90781e16b4a8a15714036620c803c886d",
		"spawn": [1.4456, 0.31, -1.9481], "rest_y": 0.31, "moved_m": 1.2},
	"et_house_2_int": {"collider": "1e43dd82032e65dc3228d508cca832d137a675eace76ca55041c6b83d0eed402",
		"mesh": "c4df8a833e8ccca23fb607dae0803771464e89994a69118497be8f9738dd17c0",
		"spawn": [1.25, 0.21, -1.85], "rest_y": 0.21, "moved_m": 1.44},
	"et_house_4_int": {"collider": "98ac254b39af4b4904c7273e41a5fce5de361baa97c542b7731b1183ebcf33a6",
		"mesh": "8c0f70d4524f610799d5cee654d9a62b79f4a8f0f2c0d37892346a7f08f90bb1",
		"spawn": [0.0, 0.31, -1.9481], "rest_y": 0.31, "moved_m": 4.21},
	"et_house_5_int": {"collider": "89950b5621078788b820ab8f68736327622ba7329defafff621f17dc82311400",
		"mesh": "9bd81fda66f816b13dcd3350a9a89e868d8b851cb1348bd10bf82a6e9a9df31e",
		"spawn": [1.4456, 0.31, -1.9481], "rest_y": 0.31, "moved_m": 0.16},
}
# THE FAILURES ARE RECORDED TOO, with the same binding. House 5's failure on the old pair is replaced by the walk above,
# not kept beside it: one line per house at any time.
const ET_SPAWN_FAILED := {}
func _et_spawn_bytes(k: String) -> Array:
	var cp := ET_INT_DIR + k + ".json"
	var gp := "res://assets/models/easttown/interiors/%s.glb" % k
	if not FileAccess.file_exists(cp) or not FileAccess.file_exists(gp):
		return ["", ""]
	return [FileAccess.get_sha256(cp), FileAccess.get_sha256(gp)]

const ET_SPAWN_DOOR_R := 1.5
func _et_spawn(d: Dictionary, k: String, dx: float, lv: Array) -> Dictionary:
	var cp = d.get("clear_path", {})
	var rt = cp.get("route", {}) if cp is Dictionary else {}
	var rows: Array = rt.get("samples", []) if rt is Dictionary else []
	var ymin := 1e9
	for s in rows: ymin = minf(ymin, float(s.get("y", 1e9)))
	var best: Array = []
	var bd := 1e9
	for s in rows:
		if String(s.get("leg_type", "")) != "flat":
			continue
		var sx := float(s.get("x", 0.0)); var sz := float(s.get("z", 0.0)); var sy := float(s.get("y", 0.0))
		if absf(sy - ymin) > 0.02:
			continue
		var dd := Vector2(sx - dx, sz - _et_front_inner_k(k)).length()
		if dd < bd:
			bd = dd; best = [sx, sy, sz]
	var formula: Array = [dx, float(lv[0]) + 0.9, _et_front_inner_k(k) + 0.75]
	if not best.is_empty() and bd > ET_SPAWN_DOOR_R:
		push_warning("east town interior %s: her nearest ground-floor flat sample is %.2f m from the door, so it is not door-side" % [k, bd])
		best = []
	if not best.is_empty():
		print("east town interior %s: spawn proven from her route sample (%.4f, %.4f, %.4f), %.2f m from the door in plan" % [k, best[0], best[1], best[2], bd])
		return {"p": [best[0], float(best[1]) + 0.05, best[2]], "proven": true}
	# NO DOOR-SIDE SAMPLE: the formula spawn is used only if a walk recorded it working on these exact bytes.
	var shas := _et_spawn_bytes(k)
	if ET_SPAWN_PROOF.has(k):
		var rec: Dictionary = ET_SPAWN_PROOF[k]
		if shas[0] == String(rec.get("collider", "")) and shas[1] == String(rec.get("mesh", "")):
			print("east town interior %s: spawn proven by a walk on these bytes (collider %s, mesh %s), player landed at y %.2f and moved" % [k, String(shas[0]).substr(0, 8), String(shas[1]).substr(0, 8), float(rec.get("landed_y", 0.0))])
			return {"p": formula, "proven": true}
		push_warning("east town interior %s: a spawn proof exists but the bytes changed (collider %s, mesh %s), so it is unproven until it is walked again" % [k, String(shas[0]).substr(0, 8), String(shas[1]).substr(0, 8)])
	elif ET_SPAWN_FAILED.has(k):
		var frec: Dictionary = ET_SPAWN_FAILED[k]
		if shas[0] == String(frec.get("collider", "")) and shas[1] == String(frec.get("mesh", "")):
			push_warning("east town interior %s: a walk on these bytes failed - the player stuck at y %.2f and never moved - so the formula spawn is NOT proven" % [k, float(frec.get("stuck_y", 0.0))])
			return {"p": formula, "proven": false}
		push_warning("east town interior %s: a failed walk is recorded for other bytes (collider %s, mesh %s), so this file has no proof either way" % [k, String(shas[0]).substr(0, 8), String(shas[1]).substr(0, 8)])
	else:
		push_warning("east town interior %s: no door-side route sample and no walk recorded on these bytes, so the formula spawn is NOT proven" % k)
	return {"p": formula, "proven": false}

func _et_interior(kit: int) -> void:
	var k: String = ET_INT[kit]
	if _et_specs.has(k): return
	var f := FileAccess.open(ET_INT_DIR + k + ".json", FileAccess.READ)
	if f == null:
		push_warning("east town interior %s: collider file missing, house stays shut" % k); return
	var j = JSON.parse_string(f.get_as_text())
	if not (j is Dictionary) or not j.has(k):
		push_warning("east town interior %s: collider file unreadable, house stays shut" % k); return
	var d: Dictionary = j[k]
	var boxes: Array = []
	for b in d.get("boxes", []):
		boxes.append({"id": String(b.get("id", "")), "center": b.center, "size": b.size})
	var ws: Array = []
	for w in d.get("walk_surfaces", []):
		# EVERY FIELD THE BUILDER NEEDS TO JUDGE A ROW. A whitelist that drops a field turns "this row is a
		# descriptor, not a surface" into "build a surface anyway", and nothing errors.
		# A descriptor row (her v10 flight rows) carries no bottom and no top: reading them here is a missing-key
		# crash that stops the whole room registering, with no bail warning to show for it. Copy what is there.
		var row := {"id": String(w.get("id", "")), "kind": String(w.get("kind", "")),
			"walkable": bool(w.get("walkable", true)), "slope_basis": String(w.get("slope_basis", ""))}
		if w.has("bottom"): row["bottom"] = w.bottom
		if w.has("top"): row["top"] = w.top
		if w.has("width"): row["width"] = float(w.width)
		ws.append(row)
	var lv: Array = d.get("levels_slab_top_y", [0.0])
	# HER OPENINGS PASS THROUGH TOO. level_openings states where the mesh leaves the floor out (house 1's stairwell).
	# The builder cannot honour a field that never reaches it, and this whitelist is where it was being dropped.
	var ops: Array = []
	for o in d.get("level_openings", []):
		ops.append({"level": o.get("level", 0), "y": float(o.get("y", 0.0)), "x": o.get("x", [0.0, 0.0]), "z": o.get("z", [0.0, 0.0])})
	# A FIELD THE RECORD CARRIES AND THIS BUILDER DOES NOT IS A FIELD NOBODY HONOURS. level_bands was added to H2's
	# record this afternoon and silently did nothing, because the spec below is built from a fixed field list and a
	# whitelist drops what it does not name - no error, no warning, a data field that is not a behaviour. So every
	# record is checked against the spec it produced: any top-level key that is neither carried nor a documented
	# evidence block is named here, once, with the count, so the next field added has to be either honoured or
	# classified on purpose.
	var carried := {"kind": 1, "raw": 1, "glb": 1, "shell_glb": 1, "hx": 1, "hz": 1, "door_x": 1, "front_z": 1,
		"door_tol": 1, "extent_x": 1, "extent_z": 1, "levels_slab_top_y": 1, "walk_surfaces": 1, "boxes": 1,
		"level_openings": 1, "spawn": 1, "spawn_proven": 1, "leaf_split": 1}
	var evidence := {"room": 1, "note": 1, "history": 1, "history_note": 1, "gate_result": 1, "measured_on": 1,
		"clear_path": 1, "stairs_runs": 1, "open_items": 1, "not_covered": 1, "file_reads": 1,
		"probe_reproval": 1, "prose_identity_check": 1, "historical_shas": 1, "mesh": 1, "mesh_sha256": 1,
		"mesh_bytes": 1, "mesh_triangles": 1, "mesh_provenance_note": 1, "collider_version": 1, "rule_version": 1,
		"reprove_statement": 1, "v23_changes": 1, "v23_current_pairing": 1, "route_sample_moves": 1,
		"lane_moves_v21": 1, "probe_family_bases": 1}
	# A FIELD ABSENT FROM THE SPEC IS NOT THE SAME AS A FIELD UNUSED. Some keys a record carries are read by another
	# consumer - a tool, the gate, a harness - and are simply not this builder's to carry; printing those alongside
	# the ones nothing reads turns the line into a list a person learns to skip. This set is the result of one grep:
	#   grep -rl <key> world/ tools/     over every uncarried key in the four east town records, 2026-12-11
	# The eight below are read by world/ or tools/. A new key is not in it, so a new key still prints.
	var read_elsewhere := {"furniture": 1, "gates": 1, "geometry_sha256": 1, "perimeter": 1,
		"probe_rows_out_of_scope": 1, "probes": 1, "thresholds": 1, "triangle_index_base": 1}
	var elsewhere: Array = []
	var unread: Array = []
	for kk in d.keys():
		var ks := String(kk)
		if carried.has(ks) or evidence.has(ks): continue
		if ks.ends_with("_note") or ks.ends_with("_probes") or ks.ends_with("_measured_on"): continue
		if ks.ends_with("_4dp") or ks.ends_with("_method"): continue
		if read_elsewhere.has(ks): elsewhere.append(ks)
		else: unread.append(ks)
	unread.sort()
	elsewhere.sort()
	if not elsewhere.is_empty():
		print("ETRECORD %s: %d field(s) not carried here but read elsewhere in world/ or tools/ - %s (not a defect)" % [k, elsewhere.size(), ", ".join(elsewhere)])
	if unread.is_empty():
		print("ETRECORD %s: every remaining top-level field is either carried into the spec or read by another consumer" % k)
	else:
		print("ETRECORD %s: %d top-level field(s) read by nothing in world/ or tools/ and not carried into this spec - %s. Each one needs carrying or a decision that it carries no behaviour." % [k, unread.size(), ", ".join(unread)])
	var dx := float(ET_DOOR_X[kit])
	# A ROOM IS A PAIR. Her interiors are interior-only by design - floor, slabs, ceiling, flight, guards, furniture - and
	# the walls live in the shell, identity transform, same origin. Loaded alone a room opens onto the field, which is
	# exactly what house 1 looked like. The shell is named here so the builder cannot be handed half a room.
	var spw: Dictionary = _et_spawn(d, k, dx, lv)
	_et_specs[k] = {"kind": k, "raw": true,
		"glb": "res://assets/models/easttown/interiors/%s.glb" % k,
		"shell_glb": "res://assets/models/easttown/%s.glb" % String(ET_SHELL_VARIANT.get(kit, ET_HOUSES[kit])),
		"hx": 2.85, "hz": 2.27, "door_x": dx, "front_z": _et_front_inner(kit),
		"door_tol": float(ET_DOOR_TOL.get(kit, 1.2)),
		# THE EXTENT THE RECORD DECLARES, so the builder can hold the floor it lays to the room the file describes.
		# Without it the builder has only the glb's bounding box, and one stray triangle in a mesh becomes floor.
		"extent_x": d.get("extent_x", []), "extent_z": d.get("extent_z", []),
		"levels_slab_top_y": lv, "walk_surfaces": ws, "boxes": boxes, "level_openings": ops,
		"spawn": spw.p, "spawn_proven": bool(spw.proven),
		# THE LEAF'S OWN NUMBERS REACH THE BUILDER. This dict is explicit, so a field missing here is a field the builder
		# never sees however the whitelist is written - that is how leaf_split stayed an orphan while the hinge lived as a
		# hand-transcribed constant. The builder compares it with the constants and errors on a disagreement.
		"leaf_split": d.get("leaf_split", {})}
const OT_HOUSES := ["ot_house_1_cream", "ot_house_2_garage", "ot_house_3_flat", "ot_house_4_bungalow", "ot_house_5_garage_balcony", "ot_house_6_tall"]
const INF_HOUSES := ["inf_1_low", "inf_2_two", "inf_3_three", "inf_4_wide", "inf_5_balcony", "inf_6_unfinished", "inf_7_shop", "inf_8_stair"]
# THE FAR RING. From street level the town's last buildings ended and the sea/far ground carried on as a flat pale slab -
# the first thing anyone notices in a screenshot, because the horizon read as a plate rather than as a city. This puts a
# ring of ordinary houses at 280 m, inside the fog's 340 m end, so the horizon is hazy silhouette. Existing GLBs, one
# MultiMesh per house type, no shadows, no collision: three draws for the whole horizon.
const RING_R := 210.0
const RING_STEP := 18.0
const RING_C := Vector2(64.0, -86.0)     # centre of the play area: x -112..240, z -186..14
const RING_SEA_Z := -185.0               # nothing is placed out over the water
func _far_ring() -> void:
	var kinds := ["res://assets/models/easttown/et_house_5_tall_rust.glb",
		"res://assets/models/easttown/et_house_2_brick_dormer.glb",
		"res://assets/models/easttown/et_house_3_shop_flat.glb"]
	var slots: Array = [[], [], []]
	# TWO DEPTHS: a nearer band at 210 m that reads as the next streets over, and a sparser one at 265 m behind it, so the
	# horizon has layers instead of one wall of identical roofs.
	# DENSE ENOUGH TO READ AS A SKYLINE, AND NOT ALL THE SAME HEIGHT. Nine metres between houses at 210 m, three rings so
	# the horizon has depth, and a deterministic height and yaw per instance (no RNG: the same town every run, so a frame
	# can be compared with the last one). Heights run 0.70 to 1.30 of the model's own.
	var rings := [[210.0, 9.0, 0.0], [265.0, 17.0, 0.11], [320.0, 26.0, 0.23]]
	var idx := 0
	for ring in rings:
		var rr: float = float(ring[0]); var st: float = float(ring[1]); var off: float = float(ring[2])
		var n: int = int(TAU * rr / st)
		for i in n:
			var a: float = TAU * float(i) / float(n) + off
			var pos := RING_C + Vector2(cos(a), sin(a)) * rr
			if pos.y < RING_SEA_Z: continue
			var hsh: float = fmod(sin(float(idx) * 12.9898) * 43758.5453, 1.0)
			var hscale: float = 0.70 + 0.60 * absf(hsh)
			var yaw: float = a + PI * 0.5 + (absf(fmod(sin(float(idx) * 78.233) * 12543.123, 1.0)) - 0.5) * 0.9
			(slots[idx % 3] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.0, hscale, 1.0)), Vector3(pos.x, 0.0, pos.y)))
			idx += 1
	for k in 3:
		var arr: Array = slots[k]
		if arr.is_empty(): continue
		var mesh: Mesh = _first_mesh(String(kinds[k]))
		if mesh == null: continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = arr.size()
		for j in arr.size(): mm.set_instance_transform(j, arr[j])
		var mmi := MultiMeshInstance3D.new(); mmi.name = "FarRing_%d" % k
		mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	print("FARRING houses=%d radius=%.0f" % [slots[0].size() + slots[1].size() + slots[2].size(), RING_R])

func _first_mesh(path: String) -> Mesh:
	var ps = load(path)
	if ps == null: return null
	var inst: Node = ps.instantiate(); var mesh: Mesh = null
	for g in inst.find_children("*", "MeshInstance3D", true, false): mesh = (g as MeshInstance3D).mesh; break
	inst.free(); return mesh

# Informal v3.1 kits: the shared door (frame + leaf, same vertex-colour material) is baked into each shell mesh at its door spot, so a closed door costs 0 draws.
# Enterable kits keep only the frame in the shell; their leaves are one MultiMesh per cell that slides open by editing the instance transform.
func _bake_inf3_doors(meshes: Dictionary, n: int) -> void:
	var dp = load("res://assets/models/informal3/inf_door_w100.glb")
	if dp == null or n == 0: return
	var inst: Node = dp.instantiate(); var frame: Mesh = null; var leaf: Mesh = null
	for g in inst.find_children("*", "MeshInstance3D", true, false):
		if String(g.name).contains("frame"): frame = (g as MeshInstance3D).mesh
		elif String(g.name).contains("leaf"): leaf = (g as MeshInstance3D).mesh
	inst.free()
	if frame == null or leaf == null: return
	var ent: Dictionary = _inf_v3_cache.get("enter", {})
	for i in n:
		var shell: Mesh = meshes.get("inf3:%d" % i)
		if shell == null: continue
		var dl: Array = _inf_v3_cache.door_local[str(i)]
		var st := SurfaceTool.new(); st.create_from(shell, 0)
		var xf := Transform3D(Basis.IDENTITY, Vector3(dl[0], dl[1], dl[2]))
		st.append_from(frame, 0, xf)
		if not ent.has(str(i)): st.append_from(leaf, 0, xf)
		var out := st.commit(); out.surface_set_material(0, shell.surface_get_material(0)); meshes["inf3:%d" % i] = out
	meshes["inf3leaf:0"] = leaf

# THE DOOR THE PLAYER IS STANDING AT. main.gd asks this every frame and offers the prompt; the toggle is the only thing
# that opens or shuts an east town leaf now, so a door the player shuts stays shut. The instance origin is the door's own
# centre (the leaf mesh spans -0.48..+0.48 around it), so the distance here is to the door, not to a hinge edge.
func et_door_near(p: Vector3, r: float) -> Array:
	var best: Array = []
	var bd := r * r
	for ri in et_leaf.size():
		var lb: Array = (et_leaf[ri] as Array)[1]
		for i in lb.size():
			var d2: float = p.distance_squared_to((lb[i] as Transform3D).origin)
			if d2 < bd:
				bd = d2; best = [ri, i]
	return best

func et_door_is_open(ri: int, i: int) -> bool:
	return bool((et_leaf[ri] as Array)[4][i])

func et_door_toggle(ri: int, i: int) -> void:
	var st: Array = (et_leaf[ri] as Array)[4]
	st[i] = not bool(st[i])

# THE SHOP DOOR THE PLAYER IS STANDING AT, the same three calls the east town leaves expose.
func far_door_near(p: Vector3, r: float) -> Array:
	var best: Array = []
	var bd := r * r
	for i in far_leaves.size():
		if bool((far_leaves[i] as Dictionary).get("enter", false)): continue
		var c: Vector3 = (far_leaves[i] as Dictionary).get("centre", Vector3.ZERO)
		var d2: float = p.distance_squared_to(c)
		if d2 < bd:
			bd = d2; best = [i]
	return best

func far_door_is_open(i: int) -> bool:
	return bool((far_leaves[i] as Dictionary).get("open", false))

# ONE PLACE THAT BUILDS A SHOP LEAF. A leaf cannot be created without knowing which shop it belongs to and whether
# that shop can be entered: an enterable shop's leaves follow its entry, a shop with no interior is a facade and gets
# the door button. Two copies of this used to exist and one of them left two leaves with no kind at all, so those
# leaves opened by neither route - not by the button, not by walking in.
func _add_far_leaf(g: Node3D, inst: Node3D, dx: float) -> void:
	far_leaves.append({"node": g, "closed": g.position, "dx": dx, "t": 0.0,
		"centre": (g.global_position if g.is_inside_tree() else inst.transform * g.position),
		"open": false, "enter": false, "kind": "", "shop": inst})

# A leaf is only valid once it knows its shop. The nearest enter door owns it; with no door in reach the shop has no
# interior and the leaf is a facade, which is a kind, not an empty string.
func _name_far_leaves() -> void:
	for fl in far_leaves:
		if String(fl.get("kind", "")) != "": continue
		var owner = fl.get("shop", null)
		var found := false
		for d in far_enter_doors:
			if d.get("shop", null) == owner:
				fl["kind"] = String(d.kind); fl["enter"] = true; found = true; break
		if not found:
			# A shop's front doors can be their own row in shops_far.json, so the shop's own instance is not the
			# leaf's owner. Measured: the phone shop's leaves sit 0.45 m from its door spot and 3.85 m from its body.
			var bd := 1e9; var bk := ""
			for d in far_enter_doors:
				var q: Array = d.p
				var dd: float = Vector2(fl.centre.x - float(q[0]), fl.centre.z - float(q[2])).length()
				if dd < bd: bd = dd; bk = String(d.kind)
			if bd <= 4.0: fl["kind"] = bk; fl["enter"] = true; found = true
		if not found: fl["kind"] = "facade"; fl["enter"] = false

func far_open_for(kind: String) -> void:
	for fl in far_leaves:
		if bool(fl.get("enter", false)) and String(fl.get("kind", "")) == kind: fl["open"] = true

func far_door_toggle(i: int) -> void:
	var fl: Dictionary = far_leaves[i]
	fl["open"] = not bool(fl.get("open", false))

var far_enter_doors: Array = []   # enterable far shops (bookstore, barber): door entries for main.gd
var far_leaves: Array = []        # [{node, closed, dx, t, centre}]: sliding door leaves, moved by position (no extra draws)
func _process(dt: float) -> void:
	var pl = get_parent().get("player")
	if pl == null: return
	# THE SHOP DOOR HAS A STATE TOO. It slid open whenever the player came within 3.5 m, so a shop door could not be
	# shut and the two leaves parted for anyone walking past. The state starts shut and main.gd's prompt is the only
	# thing that changes it, the same rule the east town house leaves follow.
	for fl in far_leaves:
		# A SHOP YOU CAN ENTER: entering opens its leaves and going away shuts them. Opening follows intent, closing
		# follows absence - that is not the walk-past behaviour this replaced, where a door opened for a passer-by.
		if bool(fl.get("enter", false)) and bool(fl.get("open", false)):
			if (pl as Node3D).global_position.distance_to(fl.centre) > 5.0: fl["open"] = false
		var t: float = move_toward(fl.t, 1.0 if bool(fl.get("open", false)) else 0.0, dt * 2.5)
		if t != fl.t:
			fl.t = t; (fl.node as Node3D).position = fl.closed + Vector3(fl.dx * t, 0, 0)
	var pp: Vector3 = (pl as Node3D).global_position
	for rec in et_leaf:
		var lmm2: MultiMesh = rec[0]; var lb: Array = rec[1]; var lo: Array = rec[2]
		var lbody2: Array = rec[3]
		var lstate: Array = rec[4]
		for i in lb.size():
			var b: Transform3D = lb[i]
			var tgt2 := 1.0 if bool(lstate[i]) else 0.0
			if lo[i] == tgt2: continue
			lo[i] = move_toward(lo[i], tgt2, dt * 2.0)
			var slid: Vector3 = b.basis * Vector3(ET_LEAF_SLIDE * lo[i], 0, 0)
			lmm2.set_instance_transform(i, Transform3D(b.basis, b.origin + slid))
			var ent: Array = lbody2[i]
			(ent[0] as Node3D).transform = Transform3D((ent[1] as Transform3D).basis, (ent[1] as Transform3D) * (ent[2] as Vector3) + slid)
	if inf_leaf.is_empty(): return
	# the scan below touches every door-leaf instance in the world; it only has work when the player moved or a leaf is still sliding
	if not _inf_busy and pp.distance_squared_to(_inf_last_pp) < 0.25: return
	_inf_last_pp = pp; _inf_busy = false
	for rec in inf_leaf:
		var mm: MultiMesh = rec[0]; var bases: Array = rec[1]; var op: Array = rec[2]
		for i in bases.size():
			var b: Transform3D = bases[i]
			var d2 := pp.distance_squared_to(b.origin)
			var tgt := 1.0 if d2 < 10.0 else 0.0
			if d2 > 400.0 and op[i] == 0.0: continue
			var o: float = op[i]
			if o == tgt: continue
			o = move_toward(o, tgt, dt * 2.0); op[i] = o
			if o != tgt: _inf_busy = true
			mm.set_instance_transform(i, Transform3D(b.basis, b.origin + b.basis * Vector3(0.85 * o, 0, 0)))

# EAST TOWN v2.1 DOOR. The frame is baked into each shell mesh at its own opening, so a closed door costs no extra draw;
# the leaf is one MultiMesh per kit whose instances slide 0.85 m in local x when the player is close, the same distance the
# asset's own doors_open animation travels. Door origin (x) is the measured opening centre per kit; z is the wall outer face.
const ET_DOOR_X := {0: 1.540, 1: 1.540, 2: 2.050, 3: 0.000, 4: 1.545, 5: 2.050}
const ET_WALL_FACE := -2.414
# ONE CONSTANT STOOD WHERE A PER-KIT VALUE BELONGS. The shop kits' front plane is 0.986 m behind the houses': the
# shop room's own front edge is -3.4000 while every house wall stands at -2.414. Every door trigger, door-view snap
# and apron offset is computed from this one number, so a lot resolving to kit 2 or 5 would put its door - and its
# apron - 0.986 m inside the room. Measured 27 Dec on the merged tree; no lot resolves to either kit today, so
# nothing a player can reach was wrong, but the next table row would have been.
const ET_WALL_FACE_BY_KIT := {0: -2.414, 1: -2.414, 2: -3.4000, 3: -2.414, 4: -2.414, 5: -3.4000}
func _et_wall_face(kit: int) -> float:
	return float(ET_WALL_FACE_BY_KIT.get(kit, ET_WALL_FACE))
# THE WALL IS PRINTED PER KIT, so a kit that lands with the wrong face says so in the log instead of putting its door
# in the wrong place quietly. Every kit's wall reads 0.1470-0.1500; anything else is a face that does not belong to
# that kit, and the line says MISMATCH.
func _et_lining(kit: int) -> float:
	# THE LINING FACE. A house's ET_FRONT_INNER is its wall's inner face, so for a house the lining and the doorway
	# picture are the same plane. A shop's ET_FRONT_INNER_SHOPS is the doorway-picture plane, 0.0200 inside the room's
	# own front edge, and the room's lining face is 0.1500 in - so a shop's wall and its picture offset are two
	# different numbers and the audit prints them in two different columns.
	if kit == 2 or kit == 5: return ET_LINING_SHOPS
	return _et_front_inner(kit)
func _et_face_audit_one(kit: int) -> void:
	var face: float = _et_wall_face(kit)
	var pic: float = _et_front_inner(kit)
	var lining: float = _et_lining(kit)
	var wall: float = absf(face - lining)
	var pic_off: float = absf(face - pic)
	var shop: bool = (kit == 2 or kit == 5)
	# door_image_offset is how far the doorway picture sits BEHIND the outer face the trigger stands on, so it means the
	# same thing on every kit: a house puts the picture on its inner face, 0.1470 in, and a shop puts it on a plane
	# 0.0200 in, with its lining a further 0.1300 behind that. Both are right; the picture can never sit outside the
	# wall, and the wall is always the room's own 0.1470-0.1500.
	var good: bool = (wall > 0.10 and wall < 0.20) and (pic_off >= 0.0 and pic_off <= wall + 0.001)
	print("ETFACE kit=%d %s face=%.4f lining=%.4f wall=%.4f door_image_plane=%.4f door_image_offset=%.4f door_x=%.4f %s" % [kit, "shop" if shop else "house", face, lining, wall, pic, pic_off, float(ET_DOOR_X[kit]), "ok" if good else "MISMATCH"])
func _et_face_audit() -> void:
	for kit in ET_DOOR_X:
		_et_face_audit_one(kit)
const ET_LEAF_SLIDE := 0.85
# WHEN THE LEAF STARTS TO OPEN, MEASURED RATHER THAN CHOSEN. It was d2 < 10.0, a 3.1623 m radius, and at a walk the
# player covers that in 0.74 s - so the door opened more than a metre before he could see it, and a shut leaf was
# never a thing anyone met. The leaf slides ET_LEAF_SLIDE at 2.0 m/s, 0.4250 s, and the player walks 4.2895 m/s
# (measured, tests/_leafreach.gd), so 1.8230 m of walking plus one capsule radius 0.2679 puts the leaf fully open at
# the moment the capsule reaches it: 2.0909 m. Nearer than that and the player pushes a door that is still moving.
const ET_LEAF_OPEN_M := 2.0909
const ET_LEAF_OPEN_D2 := ET_LEAF_OPEN_M * ET_LEAF_OPEN_M
var et_leaf: Array = []   # [{mm, bases, ops}]: sliding east town door leaves, moved by instance transform (no extra draws)
# ONE ENTRY PER EAST TOWN SHELL INSTANCE: [MultiMesh, instance index, base transform]. A seamless room stands inside its own
# shell, so the district's shell for that lot must step aside while the body is inside - the same mesh cannot be world-lit
# on the outside and on the interior AO model on the inside, and the baked copy is the one that carries the interior model.
var et_shells: Array = []
func _bake_et_doors(meshes: Dictionary) -> void:
	var dp = load("res://assets/models/easttown/et_door_w100.glb")
	if dp == null: return
	var inst: Node = dp.instantiate(); var frame: Mesh = null; var leaf: Mesh = null
	for g in inst.find_children("*", "MeshInstance3D", true, false):
		if String(g.name).contains("frame"): frame = (g as MeshInstance3D).mesh
		elif String(g.name).contains("leaf"): leaf = (g as MeshInstance3D).mesh
	inst.free()
	if frame == null or leaf == null:
		print("ETDOOR MISSING: frame ", frame != null, " leaf ", leaf != null); return
	for k in ET_DOOR_X:
		var shell: Mesh = meshes.get("et:%d" % k)
		if shell == null: continue
		var st := SurfaceTool.new(); st.create_from(shell, 0)
		st.append_from(frame, 0, Transform3D(Basis.IDENTITY, Vector3(float(ET_DOOR_X[k]), 0.0, _et_wall_face(int(k)))))
		var out := st.commit(); out.surface_set_material(0, shell.surface_get_material(0)); meshes["et:%d" % k] = out
	meshes["etleaf:0"] = leaf

func _house_multimeshes() -> void:
	var meshes := {}
	for i in OT_HOUSES.size(): meshes["ot:%d" % i] = _first_mesh("res://assets/models/oldtown/%s.glb" % OT_HOUSES[i])
	for i in ET_HOUSES.size(): meshes["et:%d" % i] = _first_mesh("res://assets/models/easttown/%s.glb" % ET_HOUSES[i])
	var inf3n: Array = _inf_v3_cache.names if _inf_v3_cache != null else []
	for i in inf3n.size(): meshes["inf3:%d" % i] = _first_mesh("res://assets/models/informal3/%s.glb" % inf3n[i])
	_bake_inf3_doors(meshes, inf3n.size())
	_bake_et_doors(meshes)
	for i in INF_HOUSES.size(): meshes["inf:%d" % i] = _first_mesh("res://assets/models/informal/%s.glb" % INF_HOUSES[i])
	for k in house_xf:
		for key in house_xf[k]:
			var mesh: Mesh = meshes.get(key)
			if mesh == null: continue
			var arr: Array = house_xf[k][key]
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
			mm.mesh = mesh; mm.instance_count = arr.size()
			for i in arr.size():
				mm.set_instance_transform(i, arr[i][0]); mm.set_instance_color(i, arr[i][1])
			var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.name = "Houses_%d_%d_%s" % [k.x, k.y, key.replace(":", "_")]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if k.x >= 900: mmi.custom_aabb = AABB(Vector3((k.x - 1000) * INF3_CELL - 10, -2, (k.y - 1000) * INF3_CELL - 10), Vector3(INF3_CELL + 20, 20, INF3_CELL + 20))
			else: mmi.custom_aabb = AABB(Vector3(k.x * CHUNK - 10, -2, k.y * CHUNK - 10), Vector3(CHUNK + 20, 20, CHUNK + 20))
			if key == "inf3leaf:0":
				var bases: Array = []
				for e2 in arr: bases.append(e2[0])
				var ops: Array = []; ops.resize(arr.size()); ops.fill(0.0)
				inf_leaf.append([mm, bases, ops])
			add_child(mmi); far_nodes.append([mmi, (0.75 if key.begins_with("inf3") else 0.75) if key.begins_with("inf") else 1.0]); stats.models += 1
			# east town door leaves: one instance per house, at that house's own door, slid by its own offset
			if key.begins_with("et:") and ET_DOOR_X.has(int(key.get_slice(":", 1))):
				var kk := int(key.get_slice(":", 1))
				var leaf_mesh: Mesh = meshes.get("etleaf:0")
				if leaf_mesh != null:
					var lmm := MultiMesh.new(); lmm.transform_format = MultiMesh.TRANSFORM_3D
					lmm.mesh = leaf_mesh; lmm.instance_count = arr.size()
					var bases: Array = []; var ops: Array = []; ops.resize(arr.size()); ops.fill(0.0)
					# A SHUT DOOR THAT NOTHING CAN TOUCH IS A PICTURE OF A DOOR. The leaf is a MultiMesh instance slid by an
					# instance transform, so it has no body and a closed door stopped nobody. One box per leaf, sized from the
					# leaf mesh's own AABB rather than from a guessed door size, and moved by the same offset the mesh is moved
					# by - the two cannot drift apart because they read the same number.
					var lbody: Array = []
					var la: AABB = leaf_mesh.get_aabb()
					for i2 in arr.size():
						var xf2: Transform3D = arr[i2][0]
						# THE LEAF SITS ON THE HEAD, NOT ON THE GROUND. The y here used to be a literal 0.0, which put the leaf's own
						# top at 1.9600 under a 2.1999 head - a 0.2399 m band above every one of the six East Town doors that no ray
						# could find, because there was nothing in it. The offset is derived from the mesh's own AABB top and the
						# aperture head, so it stays correct for any head or any leaf height rather than pinning today's number.
						var lhead: float = ET_APERTURE_HEAD - la.end.y
						var b2 := Transform3D(xf2.basis, xf2 * Vector3(float(ET_DOOR_X[kk]), 0.0, _et_wall_face(kk)) + Vector3(0.0, lhead, 0.0))
						bases.append(b2); lmm.set_instance_transform(i2, b2)
						var lb := StaticBody3D.new()
						var lc := CollisionShape3D.new(); var lsh := BoxShape3D.new()
						lsh.size = la.size; lc.shape = lsh
						lb.add_child(lc)
						lb.transform = Transform3D(b2.basis, b2 * la.get_center())
						add_child(lb)
						lbody.append([lb, b2, la.get_center()])
					for i3 in arr.size(): et_shells.append([mm, i3, arr[i3][0]])
					var lmi := MultiMeshInstance3D.new(); lmi.multimesh = lmm
					lmi.name = String(mmi.name).replace("Houses_", "ETLeaves_")
					lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					lmi.custom_aabb = mmi.custom_aabb
					# EACH LEAF HAS A STATE, AND THE PLAYER DECIDES IT. Until now a leaf slid open whenever the player came within
					# ET_LEAF_OPEN_M and there was no way to shut a door: any door you shut reopened the moment you walked up to it.
					# The state is per instance and starts shut, because a closed house has a shut door; main.gd's prompt flips it
					# and the collider is moved by the same slide in both directions, so a shut door stops the player.
					var st5: Array = []; st5.resize(arr.size()); st5.fill(false)
					add_child(lmi); et_leaf.append([lmm, bases, ops, lbody, st5]); stats.models += 1

# perimeter walls (Hotaru wall kit v1): straights as one MultiMesh per zone, gate as a single model, box colliders per edge with the gate left open.
const ZONES := [["mil", -220.0, -130.0, 112.0, 200.0, -173.0, 112.0]]
func _walls() -> void:
	for z in ZONES:
		var kit: String = z[0]
		var sp = load("res://assets/models/walls/wall_%s_straight.glb" % kit); var gp = load("res://assets/models/walls/wall_%s_gate.glb" % kit)
		if sp == null or gp == null: continue
		var mesh: Mesh = null
		var sn: Node3D = sp.instantiate()
		for g in sn.find_children("*", "MeshInstance3D", true, false): mesh = (g as MeshInstance3D).mesh
		if mesh == null: continue
		var x0: float = z[1]; var x1: float = z[2]; var z0: float = z[3]; var z1: float = z[4]; var gx: float = z[5]; var gz: float = z[6]
		var xf: Array = []   # transforms
		var body := StaticBody3D.new(); add_child(body)
		var edges := [[x0, z0, x1, z0, 0.0], [x0, z1, x1, z1, 180.0], [x0, z0, x0, z1, 90.0], [x1, z0, x1, z1, -90.0]]
		for e in edges:
			var horiz: bool = e[1] == e[3]
			var a: float = e[0] if horiz else e[1]; var b: float = e[2] if horiz else e[3]
			var has_gate: bool = horiz and absf(e[1] - gz) < 0.1
			var n := int(ceil((b - a) / 4.3)); var step := (b - a) / n
			var segs: Array = []   # [from,to] collider spans along the edge
			if has_gate: segs = [[a, gx - 4.2], [gx + 9.6, b]]
			else: segs = [[a, b]]
			for i in n:
				var c := a + (i + 0.5) * step
				if has_gate and c > gx - 4.5 and c < gx + 9.8: continue
				var pos := Vector3(c, 0, e[1]) if horiz else Vector3(e[0], 0, c)
				xf.append(Transform3D(Basis(Vector3.UP, deg_to_rad(e[4])), pos))
			for sg in segs:
				if sg[1] - sg[0] < 0.5: continue
				var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
				var len: float = sg[1] - sg[0]; var mid: float = (sg[0] + sg[1]) / 2.0
				bs.size = Vector3(len, 4.0, 1.0) if horiz else Vector3(1.0, 4.0, len); cs.shape = bs
				cs.position = Vector3(mid, 2.0, e[1]) if horiz else Vector3(e[0], 2.0, mid); body.add_child(cs)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xf.size()
		for i in xf.size(): mm.set_instance_transform(i, xf[i])
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(x0 - 10, -2, z0 - 10), Vector3(x1 - x0 + 20, 14, z1 - z0 + 20))
		add_child(mmi); far_nodes.append([mmi, 2.0]); stats.models += 1
		var gn: Node3D = gp.instantiate(); gn.position = Vector3(gx, 0, gz); add_child(gn)
		for g in gn.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far_nodes.append([g, 2.0])
		sn.queue_free()

# exact collision from the model's own mesh (pier deck and rails, access ramp/steps)
func _trimesh(n: Node3D) -> void:
	for g in n.find_children("*", "MeshInstance3D", true, false):
		(g as MeshInstance3D).create_trimesh_collision()

func _pier_access() -> void:
	var kind := "pier_steps_8m" if OS.get_environment("AL_PIERSTEPS") == "1" else "pier_ramp_8m"
	var ps = load("res://assets/models/pier/%s.glb" % kind)
	if ps == null: return
	var n: Node3D = ps.instantiate(); n.position = Vector3(-80.0, 0, -185.0); n.rotation_degrees.y = 180.0; add_child(n); stats.models += 1
	_trimesh(n)
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far_nodes.append([g, 2.0])

# roadkit v2 pieces: junction fillets (one MultiMesh, 1 draw call), turn loops, the 9 m lane at x=-120, landmark tower with a box collider
func _glb_mesh(path: String) -> MeshInstance3D:
	var ps = load(path)
	if ps == null: return null
	var n: Node = ps.instantiate()
	var ms := n.find_children("*", "MeshInstance3D", true, false)
	if ms.is_empty(): return null
	var mi: MeshInstance3D = ms[0]; mi.get_parent().remove_child(mi); n.free(); return mi

func _roadfx() -> void:
	var rm := StandardMaterial3D.new(); rm.vertex_color_use_as_albedo = true; rm.albedo_color = Color(1.55, 1.55, 1.55); rm.roughness = 1.0  # lift Hotaru's dark asphalt to the far-field road grey
	var rm2 := rm.duplicate() as StandardMaterial3D; rm2.albedo_color = Color(2.1, 2.1, 2.1)  # loop and lane meshes are darker than the fillet
	var fm := _glb_mesh("res://assets/models/roadkit/junction_fillet_r6.glb")
	if fm != null:
		var cs: Array = RoadFx.corners()
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = fm.mesh; fm.mesh.surface_set_material(0, rm); mm.instance_count = cs.size()
		for i in cs.size():
			var k: Array = cs[i]; var rot := 0.0
			if k[2] < 0 and k[3] < 0: rot = 90.0
			elif k[2] < 0 and k[3] > 0: rot = 180.0
			elif k[2] > 0 and k[3] > 0: rot = 270.0
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(rot)), Vector3(k[0] + k[2] * 6.5, 0.0, k[1] + k[3] * 6.5)))
		var mmi := MultiMeshInstance3D.new(); mmi.name = "JunctionFillets"; mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi); far_nodes.append([mmi, 1.5]); stats.models += 1
		fm.free()
	for z in RoadFx.LOOPS:
		var lm := _glb_mesh("res://assets/models/roadkit/road_turn_loop_r9.glb")
		if lm == null: break
		lm.material_override = rm2; lm.position = Vector3(416.5, 0.0, z); lm.rotation_degrees.y = 270.0; lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(lm)
	for ln in RoadFx.LANES:
		var z: float = ln[1]
		while z < ln[2] - 0.01:
			var len := minf(20.0, ln[2] - z)
			var lm := _glb_mesh("res://assets/models/roadkit/road_lane_9_20_worn.glb")
			if lm == null: break
			lm.material_override = rm2; lm.position = Vector3(ln[0], 0.0, z + len / 2.0); lm.scale = Vector3(1, 1, len / 20.0); lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(lm)
			z += len
	var tm := _glb_mesh("res://assets/models/roadkit/landmark_tower.glb")
	if tm != null:
		tm.name = "LandmarkTower"; tm.position = RoadFx.TOWER; add_child(tm); stats.models += 1
		var body := StaticBody3D.new(); var cs2 := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(24.6, 81.0, 24.6); cs2.shape = bs
		body.position = RoadFx.TOWER + Vector3(0, 40.5, 0); body.add_child(cs2); add_child(body)

# onsen lot ONS1 + pond + backdrop hills (Hotaru onsen kit v1). Hills are half buried and use the mesh as collider (gentle domes).
# Hotaru placement r1 + hills v1.5: onsen on ONS1_NEW (replaces the old bathhouse and pond), ryokan (trim: the full one is 30x23 m and does not fit RYO1) and cabin, fronts toward +X
const ONSEN := [["hills_onsen_exterior", -273.47, 192.38, 270.0, "box", 2.0, "hills"], ["hills_ryokan_exterior", -275.53, 163.97, 270.0, "box", 2.0, "hills"], ["hills_cabin_exterior", -300.5, 194.11, 270.0, "box", 2.0, "hills"],
	["hill_r20", -290.0, 238.0, 0.0, "tri", 4.0]]
func _onsen() -> void:
	for o in ONSEN:
		var ps = load("res://assets/models/%s/%s.glb" % [o[6] if o.size() > 6 else "onsen", o[0]])
		if ps == null: continue
		var n: Node3D = ps.instantiate(); n.position = Vector3(o[1], 0, o[2]); n.rotation_degrees.y = o[3]; add_child(n); stats.models += 1
		for g in n.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far_nodes.append([g, o[5]])
		if o[4] == "tri": _trimesh(n)
		else:
			var aabb := AABB(); var first := true
			for g in n.find_children("*", "MeshInstance3D", true, false):
				var ab: AABB = (g as MeshInstance3D).get_aabb()
				aabb = ab if first else aabb.merge(ab); first = false
			var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
			var sz := aabb.size; if int(o[3]) % 180 == 90: sz = Vector3(sz.z, sz.y, sz.x)
			bs.size = sz; cs.shape = bs; body.position = Vector3(o[1], sz.y / 2.0, o[2]) + Basis(Vector3.UP, deg_to_rad(float(o[3]))) * Vector3(aabb.get_center().x, 0, aabb.get_center().z); body.add_child(cs); add_child(body)

# Hotaru street props (placement CSV v6, rows validated against roads, lots and zones): one MultiMesh per asset (plain nodes for the ten bins and bollards, see PLAIN), thin colliders on poles, lights and trees.
const PROP_R := {"prop_streetlight": 0.25, "prop_utility_pole": 0.3, "tree_zelkova": 0.35, "tree_sakura": 0.35, "prop_traffic_light": 0.25, "prop_bus_stop": 0.3}
const PLAIN := ["prop_trash_bin", "prop_bollard"]   # ten instances total: plain nodes, no MultiMesh
const BAKE := ["prop_cone", "prop_manhole", "prop_bicycle"]   # sparse small props: baked into ONE mesh (1 draw) instead of one MultiMesh each
const TREE_MIN := 1.2
const TREE_MAX := 1.7
func _props() -> void:
	var f := FileAccess.open("res://data/props.json", FileAccess.READ)
	if f == null: return
	var rows: Array = JSON.parse_string(f.get_as_text())["props"]
	var by := {}
	for r in rows:
		if r[0] == "prop_streetlight" and not (r[1] > -140.0 and r[1] < 140.0 and r[3] > -140.0 and r[3] < 40.0): continue   # replaced by lights v2 outside the core
		if not by.has(r[0]): by[r[0]] = []
		by[r[0]].append(r)
	var body := StaticBody3D.new(); body.name = "PropColliders"
	var bake := SurfaceTool.new(); var bake_n := 0; var bake_mat: Material = null
	for a in by:
		var pm := _glb_mesh("res://assets/models/props/%s.glb" % a)
		if pm == null: continue
		var l: Array = by[a]
		if BAKE.has(a):
			if bake_mat == null:
				bake_mat = pm.mesh.surface_get_material(0); bake.begin(Mesh.PRIMITIVE_TRIANGLES); bake.set_material(bake_mat)
			for r in l:
				bake.append_from(pm.mesh, 0, Transform3D(Basis(Vector3.UP, deg_to_rad(r[4])) * Basis(Vector3.RIGHT, deg_to_rad(float(r[5])) if r.size() > 5 else 0.0), Vector3(r[1], r[2], r[3]))); bake_n += 1   # optional r[5]: kickstand lean about the bike long axis (X), degrees
			pm.free(); continue
		# Ten pavement props (bins, bollards) draw as plain nodes rather than a MultiMesh. A MultiMesh earns its
		# keep at hundreds of instances; at ten it saves nothing measurable, and the container built here for
		# these two assets drew nothing on screen while a freshly built one on the same node drew fine. Plain
		# nodes remove the whole class of problem. When these props are in the hundreds, bring the MultiMesh
		# back deliberately, with a profile behind it.
		if PLAIN.has(a):
			for i in l.size():
				var r: Array = l[i]
				var mi := MeshInstance3D.new()
				mi.mesh = pm.mesh
				mi.position = Vector3(r[1], r[2], r[3])
				mi.rotation_degrees.y = float(r[4])
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.name = "Props_%s_%d" % [a, i]
				add_child(mi)
				stats.models += 1
			pm.free()
			continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = pm.mesh; mm.instance_count = l.size()
		for i in l.size():
			var r: Array = l[i]
			var ts := 1.0
			if a.begins_with("tree_"): ts = TREE_MIN + (TREE_MAX - TREE_MIN) * float(hash("%.1f,%.1f" % [r[1], r[3]]) % 1000) / 1000.0  # street trees 8 to 12 m in the 1.12x world
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(r[4])).scaled(Vector3.ONE * ts), Vector3(r[1], r[2], r[3])))
			if PROP_R.has(a):
				var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = PROP_R[a] * minf(ts, 1.3); sh.height = 3.0; cs.shape = sh
				cs.position = Vector3(r[1], r[2] + 1.5, r[3]); body.add_child(cs)
		var mmi := MultiMeshInstance3D.new(); mmi.name = "Props_" + a; mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi); far_nodes.append([mmi, 0.8 if PROP_R.has(a) else 0.4]); stats.models += 1
		pm.free()
	if bake_n > 0:
		var bmi := MeshInstance3D.new(); bmi.name = "Props_baked_small"; bmi.mesh = bake.commit(); bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bmi); far_nodes.append([bmi, 0.4]); stats.models += 1
	_lights_v2(body)
	_far_shops(body)
	_prison(body)
	_mountains(body)
	_scatter(body)
	add_child(body)

# Far-field shops (Hotaru placement_r1: barber, electronics, clothing, bookstore) and the phone shop v1.2 exterior with its two doors.
# Static scene instances (body + door leaves, doors stay closed, no animation, no interior wired). Body collider = mesh bounds with the front apron/awning left out.
# Hotaru mountains v1.4 (round 4) south barrier and east foothill, placement_mountains_v2 (data/mountains.json). One mesh per piece, no shadows, seen from far away; colliders are the approximate core boxes.
func _mountains(body: StaticBody3D) -> void:
	var f := FileAccess.open("res://data/mountains.json", FileAccess.READ)
	if f == null: return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	for r in d["rows"]:
		var ps = load("res://assets/models/mountains/%s.glb" % r[0])
		if ps == null: continue
		var inst: Node3D = (ps as PackedScene).instantiate()
		inst.name = "Mtn_%s_%d" % [r[0], int(r[1])]; inst.position = Vector3(r[1], 0.0, r[2]); inst.rotation_degrees.y = float(r[3])
		add_child(inst)
		for g in inst.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far_nodes.append([g, 4.0])
		stats.models += 1
		var core: Dictionary = d["cores"][r[0]]
		var bs := BoxShape3D.new(); bs.size = Vector3(core.size[0], core.size[1], core.size[2])
		var cs := CollisionShape3D.new(); cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(r[3]))), inst.position) * Transform3D(Basis.IDENTITY, Vector3(core.center[0], core.center[1], core.center[2]))
		body.add_child(cs)

# Hotaru prison kit v3 (data/prison_v3.json). Walls and watchtowers are one MultiMesh each (1 draw), the gate and three buildings are single models. Box colliders per model from the kit's colliders.json.
func _prison(body: StaticBody3D) -> void:
	var f := FileAccess.open("res://data/prison_v3.json", FileAccess.READ)
	if f == null: return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var multi := {}
	for r in d["rows"]:
		var ps = load("res://assets/models/prison3/%s.glb" % r[0])
		if ps == null: continue
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(r[3]))), Vector3(r[1], 0.0, r[2]))
		for b in d["colliders"].get(r[0], []):
			var bs := BoxShape3D.new(); bs.size = Vector3(b.s[0], b.s[1], b.s[2])
			var cs := CollisionShape3D.new(); cs.shape = bs
			cs.transform = xf * Transform3D(Basis.IDENTITY, Vector3(b.c[0], b.c[1], b.c[2])); body.add_child(cs)
		if r[0] == "pri_wall" or r[0] == "pri_watchtower":
			if not multi.has(r[0]): multi[r[0]] = []
			multi[r[0]].append(xf)
			continue
		var inst: Node3D = (ps as PackedScene).instantiate(); inst.name = String(r[0]); inst.transform = xf; add_child(inst); stats.models += 1
		for g in inst.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; far_nodes.append([g, 2.0])
	for k in multi:
		var sn: Node3D = (load("res://assets/models/prison3/%s.glb" % k) as PackedScene).instantiate()
		var mesh: Mesh = null
		for g in sn.find_children("*", "MeshInstance3D", true, false): mesh = (g as MeshInstance3D).mesh
		sn.queue_free()
		if mesh == null: continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = multi[k].size()
		for i in multi[k].size(): mm.set_instance_transform(i, multi[k][i])
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.name = "Prison_" + k; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-60, -2, 180), Vector3(60, 16, 48))
		add_child(mmi); far_nodes.append([mmi, 2.0]); stats.models += 1

func _far_shops(body: StaticBody3D) -> void:
	var f := FileAccess.open("res://data/shops_far.json", FileAccess.READ)
	if f == null: return
	var fd: Dictionary = JSON.parse_string(f.get_as_text())
	var ent: Dictionary = fd.get("enter", {})
	for r in fd["rows"]:
		var ps = load("res://assets/models/shops_far/%s.glb" % r[0])
		if ps == null: continue
		var inst: Node3D = (ps as PackedScene).instantiate()
		inst.name = "Far_" + String(r[0]); inst.position = Vector3(r[1], 0.0, r[2]); inst.rotation_degrees.y = float(r[3])
		add_child(inst)
		if String(r[0]) == "shop_door_slide_double_240":   # phone shop front doors: the two leaves slide aside when the player is near
			for g in inst.find_children("*", "MeshInstance3D", true, false):
				var gn2 := String(g.name)
				if gn2.ends_with("_leafL") or gn2.ends_with("_leafR"):
					_add_far_leaf(g, inst, -1.1 if gn2.ends_with("_leafL") else 1.1)
		if ent.has(String(r[0])):   # enterable far shop: door spot (outside the body collider), return spot, and the two leaves that slide aside when the player is near
			var e: Dictionary = ent[String(r[0])]
			var fr: Vector3 = inst.transform.basis * Vector3(0, 0, -1)
			var dw: Vector3 = inst.transform * Vector3(float(e.x), 0.0, float(e.z))
			far_enter_doors.append({"kind": e.kind, "label": e.label, "shop": inst, "p": [dw.x, 0.0, dw.z], "side": 1 if fr.x >= 0.0 else -1, "ret": [dw.x + fr.x * 1.9, 0.0, dw.z + fr.z * 1.9]})
			var centre: Vector3 = inst.transform * Vector3(float(e.x), 0.0, float(e.wall_z))
			for g in inst.find_children("*", "MeshInstance3D", true, false):
				var gn := String(g.name)
				if gn.ends_with("_door_l") or gn.ends_with("_door_r"):
					_add_far_leaf(g, inst, -1.34 if gn.ends_with("_door_l") else 1.34)
		var box := AABB(); var first := true
		for g in inst.find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			if String(g.name).contains("_door"):
				gi.visibility_range_end = 30.0; gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				far_nodes.append([gi, 1.5])
				if gi is MeshInstance3D:
					var ab: AABB = (gi as MeshInstance3D).get_aabb(); box = ab if first else box.merge(ab); first = false
		stats.models += 1
		if float(r[4]) < 0.0 or first: continue
		var bs := BoxShape3D.new(); bs.size = Vector3(box.size.x, box.size.y, box.size.z - float(r[4]))
		var cs := CollisionShape3D.new(); cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(r[3]))), inst.position) * Transform3D(Basis.IDENTITY, Vector3(box.get_center().x, box.size.y / 2.0, box.position.z + float(r[4]) + (box.size.z - float(r[4])) / 2.0))
		body.add_child(cs)
	_name_far_leaves()

# PROCEDURAL scatter (not a Hotaru placement): grass and rocks on the empty park lawn (map_v4 park zone x 9..61, z -20..-1, inset 3 m from roads).
# Fixed seed, one MultiMesh per kind, large rocks get thin cylinder colliders. Economy builds only clump + small rock (2 draws).
const SCATTER_RECT := Rect2(12.0, -17.0, 46.0, 14.0)
const SCATTER := [["grass_clump", 70, 0.8, 1.3, true], ["rock_small", 16, 0.8, 1.4, true], ["grass_tuft", 160, 0.8, 1.4, false], ["rock_large", 7, 0.8, 1.2, false]]   # kind, count, scale min, scale max, on Economy
func _scatter(body: StaticBody3D) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 4242
	var econ: bool = Quality.tier == 0
	var rocks: Array = []
	for sp in SCATTER:
		if econ and not sp[4]: continue
		var pm := _glb_mesh("res://assets/models/props/prop_%s.glb" % sp[0])
		if pm == null: continue
		var n: int = sp[1]; var is_rock: bool = String(sp[0]).begins_with("rock")
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = pm.mesh; mm.instance_count = n
		var big: bool = sp[0] == "rock_large"
		for i in n:
			var pos := Vector2.ZERO; var ok := false
			for tries in 30:
				pos = Vector2(rng.randf_range(SCATTER_RECT.position.x, SCATTER_RECT.end.x), rng.randf_range(SCATTER_RECT.position.y, SCATTER_RECT.end.y))
				ok = true
				if is_rock:
					for q in rocks:
						if pos.distance_to(q) < 4.0: ok = false; break
				if ok: break
			var sc: float = rng.randf_range(sp[2], sp[3])
			if is_rock: rocks.append(pos)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(pos.x, 0.0, pos.y)))
			if big:
				var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 0.95 * sc; sh.height = 1.0; cs.shape = sh
				cs.position = Vector3(pos.x, 0.5, pos.y); body.add_child(cs)
		var mmi := MultiMeshInstance3D.new(); mmi.name = "Scatter_" + String(sp[0]); mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi); far_nodes.append([mmi, 0.9]); stats.models += 1
		pm.free()

# Lights v2: 253 poles in 4 designs, one day MultiMesh and one night MultiMesh per design (10 draws at most; only the lit state is visible).
# Each lamp has a switch offset (-20..+20 min). Night MM is sorted ascending, day MM descending, so "lamps on" is always a prefix: stagger without per-instance work.
var lamp_sets: Array = []   # [day_mmi, night_mmi, offs_asc]
func _read_lights(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var j = JSON.parse_string(f.get_as_text())
	if typeof(j) != TYPE_DICTIONARY or not j.has("designs"): return {}
	var d = j["designs"]
	return d if typeof(d) == TYPE_DICTIONARY else {}

func _lights_v2(body: StaticBody3D) -> void:
	# TWO FILES, ONE POLE PER POSITION. lights_v2.json is Hotaru's whole-map set and keeps working; lights_v2_town.json is
	# her town-specific set and wins wherever the two overlap, because a second pole on the same corner is two poles. The
	# overlap test is 1 m in both x and z, and it is checked across every design, so a victorian and an led pole on the same
	# corner do not both stand there either.
	var town := _read_lights("res://data/lights_v2_town.json")
	var base := _read_lights("res://data/lights_v2.json")
	if base.is_empty() and town.is_empty(): return
	var ds := {}
	for a in town: ds[a] = (town[a] as Array).duplicate()
	for a in base:
		var keep: Array = []
		for r in base[a]:
			var dup := false
			for b in town:
				for t in town[b]:
					if absf(float(t[0]) - float(r[0])) <= 1.0 and absf(float(t[1]) - float(r[1])) <= 1.0: dup = true; break
				if dup: break
			if not dup: keep.append(r)
		if keep.is_empty(): continue
		if not ds.has(a): ds[a] = []
		(ds[a] as Array).append_array(keep)
	# CORNER POLES. A crossing was the one place the town went dark: measured before this change, no lamp stood within 15 m of
	# any of the seven core junctions and the nearest was 49.9 m away, while the signals, crossing bars and fillets were all there.
	# The corner list has TWO sources, because they are two different road networks: the core crossings come from district.json's
	# road spans, and the outer grid comes from data/fillets.json, the same file the fillet patches are built from. A corner only
	# counts where one of its two streets already carries a lamp within 26 m of it - a junction that joins no lit street gets
	# nothing. Position: the fillet arc has radius 6 with its centre 12.5 m out from the junction, so 7.2 m out from the junction
	# centre is 1.5 m clear of the arc, 0.7 m behind each kerb, and never inside the crossing. Design follows Hotaru's rule: a
	# corner shared with a main street wears the main lamp, otherwise the standard one. A corner pole within 1 m of a row already
	# in the files is dropped by the same 1 m test used everywhere else.
	var corner_pts := {}   # "x,z,sx,sz" -> true
	var dpath := "res://data/district.json"
	if FileAccess.file_exists(dpath):
		var dj = JSON.parse_string(FileAccess.get_file_as_string(dpath))
		if typeof(dj) == TYPE_DICTIONARY and dj.has("roads"):
			var rr: Array = dj["roads"]
			for i in rr.size():
				for j in range(i + 1, rr.size()):
					var a1: Dictionary = rr[i]; var a2: Dictionary = rr[j]
					if String(a1["axis"]) == String(a2["axis"]): continue
					var rz: Dictionary = a1 if String(a1["axis"]) == "z" else a2
					var rx: Dictionary = a1 if String(a1["axis"]) == "x" else a2
					var zlo: float = minf(float(rz["from"]), float(rz["to"])); var zhi: float = maxf(float(rz["from"]), float(rz["to"]))
					var xlo: float = minf(float(rx["from"]), float(rx["to"])); var xhi: float = maxf(float(rx["from"]), float(rx["to"]))
					var jx := float(rz["at"]); var jz := float(rx["at"])
					if jx < xlo or jx > xhi or jz < zlo or jz > zhi: continue
					for sx in [1.0, -1.0]:
						for sz in [1.0, -1.0]:
							corner_pts["%.2f,%.2f,%d,%d" % [jx, jz, int(sx), int(sz)]] = true
	for k in RoadFx.corners():
		corner_pts["%.2f,%.2f,%d,%d" % [float(k[0]), float(k[1]), int(float(k[2])), int(float(k[3]))]] = true
	var corner_rows := 0; var corner_skipped_dark := 0; var corner_dup := 0
	for key in corner_pts:
		var f := String(key).split(",")
		var jx := float(f[0]); var jz := float(f[1]); var sx := float(f[2]); var sz := float(f[3])
		var lit := false
		for a in ds:
			for r in ds[a]:
				var rx := float(r[0]); var rz := float(r[1])
				if absf(rx - jx) <= 10.0 and absf(rz - jz) <= 60.0: lit = true; break
				if absf(rz - jz) <= 10.0 and absf(rx - jx) <= 60.0: lit = true; break
			if lit: break
		if not lit: corner_skipped_dark += 1; continue
		var px := jx + sx * 7.197; var pz := jz + sz * 7.197
		# HER ROWS WIN A CORNER. Her file already stands 30 corner poles, at 1.7 m from the position this rule computes, so a
		# 3 m test against her rows keeps one lamp per corner: hers stands, the computed one is dropped. Against the whole-map
		# rows the ordinary 1 m test is enough - those were placed without any corner rule.
		var dup := false
		for a in ds:
			var lim := 3.0 if town.has(a) else 1.0
			for r in ds[a]:
				if absf(float(r[0]) - px) <= lim and absf(float(r[1]) - pz) <= lim: dup = true; break
			if dup: break
		if dup: corner_dup += 1; continue
		var des := "streetlight_main_7m" if (absf(jx) < 0.01 or absf(jz + 38.75) < 0.01) else "streetlight_standard_5m"
		_corner_cands.append([jx, jz, px, pz, des])
		corner_rows += 1
	print("LAMPCORNERS candidates=%d pending=%d dark=%d dup=%d" % [corner_pts.size(), corner_rows, corner_skipped_dark, corner_dup])
	for a in ds:
		var pms := []
		for st in ["off", "on"]: pms.append(_glb_mesh("res://assets/models/lights_v2/%s_%s.glb" % [a, st]))
		var cells := {}
		for r in ds[a]:
			var k := Vector2i(int(floor(r[0] / 120.0)), int(floor(r[1] / 120.0)))
			if not cells.has(k): cells[k] = []
			cells[k].append(r)
			var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 0.25; sh.height = 3.0; cs.shape = sh
			cs.position = Vector3(r[0], 1.5, r[1]); body.add_child(cs)
		for k in cells:
			var l: Array = cells[k]
			l.sort_custom(func(p, q): return p[3] < q[3])
			var n := l.size()
			var mis := []
			for si in 2:
				if pms[si] == null: mis.append(null); continue
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = (pms[si] as MeshInstance3D).mesh; mm.instance_count = n
				for i in n:
					var r: Array = l[i] if si == 1 else l[n - 1 - i]
					mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(r[2])), Vector3(r[0], 0.0, r[1])))
				var mmi := MultiMeshInstance3D.new(); mmi.name = "Lights_%s_%s_%d_%d" % [a, "on" if si == 1 else "off", k.x, k.y]; mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mmi); far_nodes.append([mmi, 0.45]); stats.models += 1
				mis.append(mmi)
			var offs := []
			for r in l: offs.append(r[3])
			lamp_sets.append([mis[0], mis[1], offs])
		for pm in pms:
			if pm != null: (pm as Node).free()
	set_lamp_hour(12.0)
	_corner_pass()

# Game hour 0..24. Lamp is on from 18:00 + offset (evening) until 06:00 - offset (morning), offset in minutes/60.
var _corner_cands: Array = []   # [jx, jz, px, pz, design]

var corner_dirs: Array = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1),
	Vector3(1, 0, 1).normalized(), Vector3(-1, 0, 1).normalized(), Vector3(1, 0, -1).normalized(), Vector3(-1, 0, -1).normalized()]

# Distance from a point at 2.5 m up to the nearest solid face. 2.5 m because a kerb and a pavement never reach that height
# and a building always does, so this counts buildings and not street furniture.
func _face_clear(space: PhysicsDirectSpaceState3D, x: float, z: float) -> float:
	var best := 99.0
	var from := Vector3(x, 2.5, z)
	for d in corner_dirs:
		var q := PhysicsRayQueryParameters3D.create(from, from + (d as Vector3) * 4.0)
		var hit := space.intersect_ray(q)
		if hit.is_empty(): continue
		var c = hit.get("collider")
		var nm := String(c.name) if c != null else ""
		if nm.contains("Ground") or nm == "SeaWall": continue
		best = minf(best, from.distance_to(hit.get("position")))
	return best

# CORNER PASS. One physics frame after the build, because colliders added in the same frame do not answer queries. Each
# corner pole is placed 7.2 m out from its junction; where a building stands within 1.5 m the pole slides along the pavement
# first - still outside the crossing - and is dropped only where there is no room. The nodes are created hidden and shown at
# the end of the pass, so no frame ever shows a corner lamp in the wrong place.
func _corner_pass() -> void:
	if _corner_cands.is_empty(): return
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var placed := {}
	var slid := 0
	var dropped := 0
	for c in _corner_cands:
		var jx := float(c[0]); var jz := float(c[1]); var px := float(c[2]); var pz := float(c[3]); var des := String(c[4])
		var moved := false
		if _face_clear(space, px, pz) < 1.5:
			for off in [3.0, -3.0, 5.0, -5.0]:
				for axis in [0, 1]:
					var nx := px + (float(off) if axis == 0 else 0.0)
					var nz := pz + (float(off) if axis == 1 else 0.0)
					if absf(nx - jx) < 7.0 and absf(nz - jz) < 7.0: continue      # stay outside the crossing
					if _face_clear(space, nx, nz) >= 1.5:
						px = nx; pz = nz; moved = true; break
				if moved: break
			if not moved:
				dropped += 1
				continue
			slid += 1
		if not placed.has(des): placed[des] = []
		(placed[des] as Array).append([px, pz, rad_to_deg(atan2(px - jx, pz - jz))])
	var total := 0
	var made := []
	for a in placed:
		var cells := {}
		for r in placed[a]:
			var k := Vector2i(int(floor(float(r[0]) / 120.0)), int(floor(float(r[1]) / 120.0)))
			if not cells.has(k): cells[k] = []
			(cells[k] as Array).append(r)
		for st in ["off", "on"]:
			var pms := _glb_mesh("res://assets/models/lights_v2/%s_%s.glb" % [a, st])
			if pms == null: continue
			for k in cells:
				var l: Array = cells[k]
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = (pms as MeshInstance3D).mesh; mm.instance_count = l.size()
				for i in l.size():
					mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(float(l[i][2]))), Vector3(float(l[i][0]), 0.0, float(l[i][1]))))
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "Lights_%s_%s_corner_%d_%d" % [a, st, k.x, k.y]
				mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.visible = false
				add_child(mmi); far_nodes.append([mmi, 0.45]); stats.models += 1
				made.append(mmi)
				total += l.size()
			(pms as Node).free()
	for n in made: (n as MultiMeshInstance3D).visible = true
	set_lamp_hour(12.0)
	print("CORNERPASS placed=%d slid=%d dropped=%d" % [total, slid, dropped])

func set_lamp_hour(h: float) -> void:
	for e in lamp_sets:
		var offs: Array = e[2]; var n := offs.size(); var on := 0
		for o in offs:
			var t := float(o) / 60.0
			if (h >= 12.0 and h >= 18.0 + t) or (h < 12.0 and h < 6.0 - t): on += 1
		if e[1] != null:
			(e[1] as MultiMeshInstance3D).multimesh.visible_instance_count = on; (e[1] as MultiMeshInstance3D).visible = on > 0
		if e[0] != null:
			(e[0] as MultiMeshInstance3D).multimesh.visible_instance_count = n - on; (e[0] as MultiMeshInstance3D).visible = n - on > 0

# Hotaru boardwalk v1: one MultiMesh per piece kind, no collision (0.11 m deck), clear of the pier, beach sets and lighthouse (data/boardwalk.json).
func _boardwalk() -> void:
	var f := FileAccess.open("res://data/boardwalk.json", FileAccess.READ)
	if f == null: return
	var by := {}
	for r in JSON.parse_string(f.get_as_text())["pieces"]:
		if not by.has(r[0]): by[r[0]] = []
		by[r[0]].append(r)
	for a in by:
		var pm := _glb_mesh("res://assets/models/boardwalk/%s.glb" % a)
		if pm == null: continue
		var l: Array = by[a]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = pm.mesh; mm.instance_count = l.size()
		for i in l.size():
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(l[i][3])), Vector3(l[i][1], 0.0, l[i][2])))
		var mmi := MultiMeshInstance3D.new(); mmi.name = "Boardwalk_" + a; mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi); far_nodes.append([mmi, 1.0]); stats.models += 1
		pm.free()

func _models() -> void:
	_onsen()
	_roadfx()
	_props()
	_boardwalk()
	_pier_access()
	_walls()
	_house_multimeshes()
	_restaurant_colliders()
	var sc := preload("res://world/seacafe.gd").new(); add_child(sc); sc.build()   # SEA1 beach cafe; the sea_shrine placeholder at (-135,-172) stood on this lot and is removed
	var co := preload("res://world/corpoffice.gd").new(); add_child(co); co.build()   # C1 office tower replaces corp_b_stepped at x 141, z -125
	var sh := preload("res://world/seahotel.gd").new(); add_child(sh); sh.build()   # H6 replaces the hotel_b_resort placeholder at x 99
	for m in MODELS:
		var dir: String = m[5] if m.size() > 5 else "seafront"
		var ps = load("res://assets/models/%s/%s.glb" % [dir, m[0]])
		if ps == null: continue
		var n: Node3D = ps.instantiate(); n.name = m[0]
		var zc: float = m[2] - (m[3] if String(m[0]).begins_with("hotel_") else 0.0)
		m = m.duplicate(); m[2] = zc
		n.position = Vector3(m[1], 0, zc); add_child(n); stats.models += 1
		var myaw: float = m[6] if m.size() > 6 else 0.0
		n.rotation_degrees.y = myaw
		for g in n.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			far_nodes.append([g, 2.0 if dir != "corporate" else 4.0])
		if String(m[0]).begins_with("sea_pier"):
			_trimesh(n)
		if m[0] == "hotel_a_tower":
			for e in far_nodes.filter(func(x): return n.is_ancestor_of(x[0])):
				(e[0] as GeometryInstance3D).visibility_range_end = 150.0; far_nodes.erase(e)
			var lp = load("res://assets/models/informal/hotel_a_tower_lod1.glb")
			if lp != null:
				var lod: Node3D = lp.instantiate(); lod.position = n.position; add_child(lod)
				for g in lod.find_children("*", "GeometryInstance3D", true, false):
					(g as GeometryInstance3D).visibility_range_begin = 150.0; (g as GeometryInstance3D).visibility_range_end = 400.0
					(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m[4]:
			var aabb := AABB(); var first := true
			for g in n.find_children("*", "MeshInstance3D", true, false):
				var ab: AABB = (g as MeshInstance3D).get_aabb()
				aabb = ab if first else aabb.merge(ab); first = false
			var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
			bs.size = aabb.size; cs.shape = bs; body.position = Vector3(m[1], aabb.size.y / 2.0, m[2]) + Basis(Vector3.UP, deg_to_rad(myaw)) * Vector3(aabb.get_center().x, 0, aabb.get_center().z)
			body.add_child(cs); add_child(body)

func _restaurant_colliders() -> void:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sea/sea_restaurant_pavilion_colliders.json"))
	var body := StaticBody3D.new(); body.name = "SeaRestaurantBody"; body.position = Vector3(139.0, 0, -174.0); add_child(body)
	for sh in doc.shapes:
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(sh.size[0], sh.size[1], sh.size[2]); cs.shape = bx
		cs.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(sh.rotation_deg[0]), deg_to_rad(sh.rotation_deg[1]), deg_to_rad(sh.rotation_deg[2]))), Vector3(sh.centre[0], sh.centre[1], sh.centre[2]))
		body.add_child(cs)

func _labels(d: Dictionary) -> void:
	if not Quality.debug_labels(): return     # never in a release build: see quality.gd debug_labels()
	var cen := {}
	for l in d.lots:
		if _in_play(l): continue
		var e: Array = cen.get(l[1], [0.0, 0.0, 0])
		e[0] += (l[2] + l[3]) / 2.0; e[1] += (l[4] + l[5]) / 2.0; e[2] += 1; cen[l[1]] = e
	for k in cen:
		var e: Array = cen[k]
		var t := Label3D.new(); t.text = ("PLACEHOLDER: %s" % k) if not (k.begins_with("Old town") or k.begins_with("East") or k.begins_with("Hotel") or k.begins_with("Corporate") or k.begins_with("Military") or k.begins_with("Prison") or k.begins_with("Airport") or k.begins_with("Hills")) else ""; t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		t.font_size = 96; t.pixel_size = 0.03; t.modulate = Color(1, 0.3, 0.2); t.no_depth_test = true
		t.position = Vector3(e[0] / e[2], 30, e[1] / e[2]); add_child(t)
		t.visibility_range_end = 160.0

# plain white dashed centre line (3 m dash, 3 m gap), skipped inside crossing roads and the v4 core
func _dashes(c: Dictionary, r: Dictionary, p: float, q: float, h: float) -> void:
	var along_x: bool = r.axis == "x"
	var t: float = ceil(p / 6.0) * 6.0
	while t + 3.0 <= q:
		var mid := t + 1.5
		var blocked := false
		for o in all_roads:
			if o.axis == r.axis: continue
			if absf(mid - o.c) < 6.5 + 3.0 and r.c >= minf(o.a, o.b) - 6.5 and r.c <= maxf(o.a, o.b) + 6.5: blocked = true; break
		if not blocked:
			var col := Color(0.93, 0.92, 0.86)
			if along_x: _quad(c, t, t + 3.0, r.c - 0.12, r.c + 0.12, 0.04, col)
			else: _quad(c, r.c - 0.12, r.c + 0.12, t, t + 3.0, 0.04, col)
		t += 6.0


# Hotaru roads v1.2.2 narrow alley pieces (data/alleys_v122.json). Baked into the 80 m far chunks (vertex colours, one draw per chunk as before) with a
# trimesh collider per chunk so the 0.18 m kerbs are step-ups. Pieces sit at y 0 (far ground visual is y -0.04, collider top -0.05).
func _alleys(chunks: Dictionary) -> void:
	var f := FileAccess.open("res://data/alleys_v122.json", FileAccess.READ)
	if f == null: return
	var rows: Array = JSON.parse_string(f.get_as_text()).rows
	var cache := {}
	var faces := {}
	for r in rows:
		var nm: String = r[0]
		if not cache.has(nm):
			var inst: Node = (load("res://assets/models/roadfit/%s.glb" % nm) as PackedScene).instantiate()
			var mi: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
			cache[nm] = mi.mesh.surface_get_arrays(0); inst.free()
		var arr: Array = cache[nm]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]; var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var bs := Basis(Vector3.UP, deg_to_rad(float(r[3])))
		var c: Dictionary = _chunk(chunks, float(r[1]), float(r[2]))
		var st: SurfaceTool = c.st; var o: Vector3 = c.origin
		var shift := Vector3(float(r[1]), 0.0, float(r[2])) - o
		var key := Vector2i(int(floor(float(r[1]) / CHUNK)), int(floor(float(r[2]) / CHUNK)))
		if not faces.has(key): faces[key] = PackedVector3Array()
		var fc: PackedVector3Array = faces[key]
		for i in ix:
			var v: Vector3 = bs * vs[i] + shift
			st.set_color(cs[i]); st.set_normal(bs * ns[i]); st.add_vertex(v)
			fc.append(v)
		faces[key] = fc
	for key in faces:
		var sh := ConcavePolygonShape3D.new(); sh.backface_collision = true; sh.set_faces(faces[key])
		var cso := CollisionShape3D.new(); cso.shape = sh; chunks[key].body.add_child(cso)

# HIDE OR RESTORE THE DISTRICT'S SHELL FOR ONE LOT. Matched by the lot's own origin, which the seamless door entry already
# carries, so nothing is hand-indexed: a shell that does not match its lot is not hidden, and the caller is told so.
func shell_at(org: Vector3, hidden: bool) -> bool:
	for r in et_shells:
		var mm: MultiMesh = r[0]
		var i: int = r[1]
		var base: Transform3D = r[2]
		if absf(base.origin.x - org.x) > 0.001 or absf(base.origin.z - org.z) > 0.001: continue
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(0.0, 0.0, 0.0)), base.origin) if hidden else base)
		return true
	return false
