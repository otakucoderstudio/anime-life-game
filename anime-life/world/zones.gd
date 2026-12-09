extends Node3D
# Zones v3 framework (stage 1): flat ground, beach, sea strip, perimeter and the highway extension for the west, east and south zones
# outside map_v7. Placeholders only: lots, roads, tunnels and mountains arrive in later stages from Hotaru's placement sheets.
const DATA := "res://data/zones_v3.json"
var world: Array
var zones: Dictionary
var cfg: Dictionary

func build() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	world = cfg.world; zones = cfg.zones
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.43, 0.58, 0.38); gm.roughness = 1.0
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.91, 0.85, 0.67); sm.roughness = 1.0
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.43, 0.63, 0.77); wm.roughness = 0.6
	var body := StaticBody3D.new(); body.name = "ZoneGroundBody"; body.position = Vector3(0, -0.55, 0); add_child(body)
	for k in zones:
		var r: Array = zones[k]
		_flat("Zone_" + String(k), r[0], r[1], r[2], r[3], -0.04, gm)
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(r[1] - r[0], 1, r[3] - r[2]); cs.shape = bs
		cs.position = Vector3((r[0] + r[1]) / 2.0, 0, (r[2] + r[3]) / 2.0); body.add_child(cs)
	for k in ["west", "east"]:   # beach on the north shore, sea beyond
		var r: Array = zones[k]
		_flat("Beach_" + String(k), r[0], r[1], -190.0, -184.0, -0.03, sm)
		var bc := CollisionShape3D.new(); var bbs := BoxShape3D.new(); bbs.size = Vector3(r[1] - r[0], 1.0, 6.0); bc.shape = bbs
		bc.position = Vector3((r[0] + r[1]) / 2.0, 0.02, -187.0); body.add_child(bc)   # solid sand: the beach strip was drawn but had no floor
		_flat("SeaBed_" + String(k), r[0] - 60.0 if k == "west" else r[0], r[1] if k == "west" else r[1] + 60.0, -250.0, -190.0, -3.0, sm)
		_flat("Sea_" + String(k), r[0] - 60.0 if k == "west" else r[0], r[1] if k == "west" else r[1] + 60.0, -250.0, -190.0, -0.35, wm)
	_highway()
	_west()
	_mountains()
	for t in cfg.tunnels:
		if t.get("placeholder", true): _tunnel(t)
	_west_tunnel()
	_harbour()
	_boat_ramp()
	_forest()
	_seam_blend()
	_perimeter()

func _flat(nm: String, x0: float, x1: float, z0: float, z1: float, y: float, mat: Material) -> void:
	var mi := MeshInstance3D.new(); mi.name = nm
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
	var a := Vector3(x0, y, z0); var b := Vector3(x1, y, z0); var c := Vector3(x1, y, z1); var d := Vector3(x0, y, z1)
	for v in [a, b, c, a, c, d]: st.add_vertex(v)
	mi.mesh = st.commit(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

# asphalt at y 0.05 (as everywhere), white edge lines and a dashed yellow centre line, one mesh with vertex colours
func _highway() -> void:
	var h: Dictionary = cfg.highway; var z: float = h.z; var w: float = h.width
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 1.0
	for sp in h.spans:
		var x0: float = sp[0]; var x1: float = sp[1]
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP)
		_q(st, x0, x1, z - w / 2.0, z + w / 2.0, 0.05, Color(0.17, 0.17, 0.18))
		_q(st, x0, x1, z - w / 2.0 + 0.3, z - w / 2.0 + 0.45, 0.06, Color(0.9, 0.9, 0.88))
		_q(st, x0, x1, z + w / 2.0 - 0.45, z + w / 2.0 - 0.3, 0.06, Color(0.9, 0.9, 0.88))
		var x := x0 + 2.0
		while x + 3.0 < x1:
			_q(st, x, x + 3.0, z - 0.1, z + 0.1, 0.06, Color(0.92, 0.78, 0.2)); x += 8.0
		var mi := MeshInstance3D.new(); mi.name = "Highway_%d" % int(x0); mi.mesh = st.commit(); mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _q(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y: float, col: Color) -> void:
	st.set_color(col)
	for v in [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]: st.add_vertex(v)

# The perimeter's own numbers, in one place, so the walls and the bounds a fly clamp reads cannot drift apart. Each wall
# box is PERIM_H tall with its centre at PERIM_H * 0.5 + PERIM_Y, so the top of every wall is PERIM_Y + PERIM_H (40.0).
const PERIM_T := 4.0
const PERIM_H := 60.0
const PERIM_Y := -20.0
# The playable bounds, for anything that has to respect them without collision (the fly clamp): the same world[] rect
# out of data/zones_v3.json that the walls read, and the walls' own top. Nothing outside this file may use the EDGE_*
# constants in world/main.gd - they belong to _build_perimeter() there, which nothing calls.
func bounds() -> Dictionary:
	if world.is_empty(): return {}
	return {"x": Vector2(float(world[0]), float(world[1])), "z": Vector2(float(world[2]), float(world[3])), "top": PERIM_Y + PERIM_H}

# invisible walls at the outer edge (the old core perimeter in main.gd is removed so the zones are walkable) plus a sea wall along the new shores
func _perimeter() -> void:
	var b := StaticBody3D.new(); b.name = "ZonePerimeter"; add_child(b)
	var t := PERIM_T; var hh := PERIM_H
	var x0: float = world[0]; var x1: float = world[1]; var z0: float = world[2]; var z1: float = world[3]
	var specs := [
		[(x0 + x1) / 2.0, z1 + t / 2.0, x1 - x0 + 2 * t, t], [x0 - t / 2.0, (z0 + z1) / 2.0, t, z1 - z0 + 2 * t], [x1 + t / 2.0, (z0 + z1) / 2.0, t, z1 - z0 + 2 * t],
		[(x0 + -340.0) / 2.0, -197.0, -340.0 - x0, 2.0], [(450.0 + x1) / 2.0, -197.0, x1 - 450.0, 2.0],   # sea walls west and east
		[(zones["west"][0] + zones["west"][1]) / 2.0, -190.0, zones["west"][1] - zones["west"][0], 2.0],   # stop at the water's edge on the zone beaches
		[(zones["east"][0] + zones["east"][1]) / 2.0, -190.0, zones["east"][1] - zones["east"][0], 2.0],
	]
	for s in specs:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(s[2], hh, s[3]); cs.shape = bs
		cs.position = Vector3(s[0], hh * 0.5 + PERIM_Y, s[1]); b.add_child(cs)

# stopgap mountain ranges: Hotaru pieces (same models and core colliders as the south barrier), no shadows, far visibility range like the core ones
func _mountains() -> void:
	var cores: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mountains.json"))["cores"]
	var body := StaticBody3D.new(); body.name = "ZoneMountainBody"; add_child(body)
	var ff = get_parent().get("far_field")
	var rows: Array = cfg.mountains.duplicate()
	var wz = JSON.parse_string(FileAccess.get_file_as_string("res://data/west_zone_v3.json"))
	var wcores: Dictionary = wz.get("cores", {})
	for m in wz.mountains: rows.append([m.model, m.x, m.z, m.yaw])
	for r in rows:
		var ps = load("res://assets/models/mountains/%s.glb" % r[0])
		if ps == null: continue
		var inst: Node3D = (ps as PackedScene).instantiate()
		inst.name = "ZMtn_%s_%d_%d" % [r[0], int(r[1]), int(r[2])]; inst.position = Vector3(r[1], 0.0, r[2]); inst.rotation_degrees.y = float(r[3])
		add_child(inst)
		for g in inst.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if ff != null: ff.far_nodes.append([g, 4.0])
		var xf0 := Transform3D(Basis(Vector3.UP, deg_to_rad(float(r[3]))), inst.position)
		var boxes: Array = []
		if cores.has(r[0]): boxes = [{"c": cores[r[0]].center, "s": cores[r[0]].size}]
		elif wcores.has(r[0]): boxes = wcores[r[0]]
		for b in boxes:
			var bs := BoxShape3D.new(); bs.size = Vector3(b.s[0], b.s[1], b.s[2])
			var cs := CollisionShape3D.new(); cs.shape = bs
			cs.transform = xf0 * Transform3D(Basis.IDENTITY, Vector3(b.c[0], b.c[1], b.c[2]))
			body.add_child(cs)
	if ff != null: ff.apply_quality()

# PLACEHOLDER tunnel through a range: two rock walls and a roof slab (boxes), concrete portal frames at both ends, ceiling lamps. Replace with Hotaru's highway_tunnel_20 / portal GLBs.
func _tunnel(t: Dictionary) -> void:
	var x0: float = t.x0; var x1: float = t.x1; var z: float = t.z; var w: float = t.w; var h: float = t.h; var rh: float = t.rock_h
	var rock := StandardMaterial3D.new(); rock.albedo_color = Color(0.42, 0.45, 0.40); rock.roughness = 1.0
	var conc := StandardMaterial3D.new(); conc.albedo_color = Color(0.62, 0.62, 0.60); conc.roughness = 0.9
	var lamp := StandardMaterial3D.new(); lamp.albedo_color = Color(1.0, 0.85, 0.5); lamp.emission_enabled = true; lamp.emission = Color(1.0, 0.8, 0.45); lamp.emission_energy_multiplier = 1.5
	var body := StaticBody3D.new(); body.name = "TunnelBody_%d" % int(x0); add_child(body)
	var side := 22.0   # rock block beside the road, from the road edge outward
	var parts := [
		[x0, x1, z - w / 2.0 - side, z - w / 2.0, 0.0, rh, rock], [x0, x1, z + w / 2.0, z + w / 2.0 + side, 0.0, rh, rock],
		[x0, x1, z - w / 2.0, z + w / 2.0, h, rh, rock],
		[x0, x0 + 1.5, z - w / 2.0, z + w / 2.0, h - 0.8, h, conc], [x1 - 1.5, x1, z - w / 2.0, z + w / 2.0, h - 0.8, h, conc],
	]
	for p in parts:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(p[1] - p[0], p[5] - p[4], p[3] - p[2]); mi.mesh = bm; mi.material_override = p[6]
		mi.position = Vector3((p[0] + p[1]) / 2.0, (p[4] + p[5]) / 2.0, (p[2] + p[3]) / 2.0); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = bm.size; cs.shape = bs; cs.position = mi.position; body.add_child(cs)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var bl := BoxMesh.new(); bl.size = Vector3(0.6, 0.15, 2.0); mm.mesh = bl
	var xs := []; var x := x0 + 10.0
	while x < x1 - 5.0:
		xs.append(x); x += 20.0
	mm.instance_count = xs.size() * 2
	for i in xs.size():
		for j in 2: mm.set_instance_transform(i * 2 + j, Transform3D(Basis.IDENTITY, Vector3(xs[i], h - 0.3, z + (-5.0 if j == 0 else 5.0))))
	var lm := MultiMeshInstance3D.new(); lm.multimesh = mm; lm.material_override = lamp; lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(lm)

# West zone v3 (Hotaru provisional placement, data/west_zone_v3.json): roads with raised sidewalks and lot massing boxes, built with the far-field helpers into 80 m chunk meshes.
func _west() -> void:
	var wz: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/west_zone_v3.json"))
	var zf = preload("res://world/farfield.gd").new()
	zf.all_roads = wz.roads
	var chunks := {}
	for r in wz.roads: zf._road(chunks, r, float(wz.road_w), float(wz.sidewalk))
	var hx := _houses_begin(wz)
	for l in wz.lots:
		if not hx.is_empty() and String(l[1]).begins_with("West homes"): _house(hx, wz, l)
		else: zf._lot(chunks, l)
	_houses_end(hx)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 1.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var ff = get_parent().get("far_field")
	for ck in chunks:
		var c: Dictionary = chunks[ck]
		var mi := MeshInstance3D.new(); mi.name = "WestChunk_%d_%d" % [ck.x, ck.y]
		mi.mesh = c.st.commit(); mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.position = c.origin
		add_child(mi)
		if ff != null: ff.far_nodes.append([mi, 1.5])
		if c.body.get_child_count() > 0:
			c.body.position = c.origin; add_child(c.body)
		else: c.body.free()
	for r in wz.reserved:
		if String(r.kind) == "Park": _flat("WestPark_" + String(r.id), r.rect[0], r.rect[1], r.rect[2], r.rect[3], 0.02, _park_mat())
	zf.free()

var _pm: StandardMaterial3D
func _park_mat() -> StandardMaterial3D:
	if _pm == null:
		_pm = StandardMaterial3D.new(); _pm.albedo_color = Color(0.36, 0.62, 0.34); _pm.roughness = 1.0
	return _pm

# Hotaru west tunnel pack v1 (data/west_tunnel_v2.json): portals, 8 modules, 4 mountain cover pieces and the checkpoint, with her v3 box colliders.
func _west_tunnel() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/west_tunnel_v2.json"))
	var body := StaticBody3D.new(); body.name = "WestTunnelBody"; add_child(body)
	var ff = get_parent().get("far_field")
	for pl in d.placements:
		var ps = load("res://assets/models/highway/%s.glb" % pl[0])
		if ps == null: continue
		var inst: Node3D = (ps as PackedScene).instantiate()
		inst.name = "WT_%s_%d" % [pl[0], int(pl[1])]
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(pl[3]))), Vector3(pl[1], 0.0, pl[2]))
		inst.transform = xf; add_child(inst)
		for g in inst.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if ff != null: ff.far_nodes.append([g, 4.0 if String(pl[0]).begins_with("mtn") else 2.0])
		for b in d.colliders.get(pl[0], []):
			var bs := BoxShape3D.new(); bs.size = Vector3(b.s[0], b.s[1], b.s[2])
			var cs := CollisionShape3D.new(); cs.shape = bs
			cs.transform = xf * Transform3D(Basis.IDENTITY, Vector3(b.c[0], b.c[1], b.c[2])); body.add_child(cs)
	if ff != null: ff.apply_quality()

# Hotaru west houses v1 (a, b, c + interiors, one mesh each): one MultiMesh per file, yaw from the lot (0 = door faces -Z). Shell boxes with the 1.6 m door gap left open and a raised
# floor slab so you can walk in; the interior mesh sits inside the shell at the same origin. The sliding door GLB is not placed yet and the upstairs of house c has no stair collider.
func _houses_begin(wz: Dictionary) -> Dictionary:
	var out := {"mm": {}, "xf": {}, "body": StaticBody3D.new(), "i": 0}
	for k in ["a", "b", "c"]:
		for sfx in ["", "_int"]:
			var ps = load("res://assets/models/westhomes/wv_house_%s%s.glb" % [k, sfx])
			if ps == null: return {}
			var found: Array = ((ps as PackedScene).instantiate() as Node3D).find_children("*", "MeshInstance3D", true, false)
			if found.is_empty(): return {}
			out.mm[k + sfx] = (found[0] as MeshInstance3D); out.xf[k + sfx] = []
	(out.body as StaticBody3D).name = "WestHouseBody"; add_child(out.body)
	return out

func _house(hx: Dictionary, wz: Dictionary, l: Array) -> void:
	var cyc: Array = wz.houses.cycle; var k: String = cyc[int(hx.i) % cyc.size()]; hx.i = int(hx.i) + 1
	var hm: Dictionary = wz.houses.models[k]
	var cx: float = (l[2] + l[3]) / 2.0; var cz: float = (l[4] + l[5]) / 2.0
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(l[7]))), Vector3(cx, 0.0, cz))
	hx.xf[k].append(xf); hx.xf[k + "_int"].append(xf)
	var X: float = hm.x; var z0: float = hm.z0; var z1: float = hm.z1; var H: float = hm.h; var t := 0.3; var g: float = float(wz.houses.door_w) * 0.5
	var body: StaticBody3D = hx.body
	for bx in [[0.0, z1 - t / 2.0, X * 2.0, t], [-X + t / 2.0, (z0 + z1) / 2.0, t, z1 - z0], [X - t / 2.0, (z0 + z1) / 2.0, t, z1 - z0],
			[(-X - g) / 2.0, z0 + t / 2.0, X - g, t], [(X + g) / 2.0, z0 + t / 2.0, X - g, t]]:
		_hbox(body, xf, Vector3(bx[0], H / 2.0, bx[1]), Vector3(bx[2], H, bx[3]))
	_hbox(body, xf, Vector3(0.0, 0.125, (z0 + z1) / 2.0), Vector3(X * 2.0 - 0.6, 0.25, z1 - z0 - 0.6))   # interior floor (top y 0.25)
	if k == "c" and wz.houses.has("stairs_c"):   # Hotaru stair data: one ramp up the 15 treads, second-floor slab with the stair hole left open
		var sc: Dictionary = wz.houses.stairs_c
		_ramp(body, xf, Vector3(sc.from[0], sc.from[1], sc.from[2]), Vector3(sc.to[0], sc.to[1], sc.to[2]), float(sc.width))
		var st: float = sc.slab_top; var hx1: float = sc.hole_x1; var hz0: float = sc.hole_z[0]; var hz1: float = sc.hole_z[1]
		var sx: float = X - 0.3; var xa: float = -X + 0.3; var za: float = z0 + 0.3; var zb: float = z1 - 0.3
		_hbox(body, xf, Vector3((hx1 + sx) / 2.0, st - 0.1, (za + zb) / 2.0), Vector3(sx - hx1, 0.2, zb - za))   # slab east of the stair head
		_hbox(body, xf, Vector3((xa + hx1) / 2.0, st - 0.1, (za + hz0) / 2.0), Vector3(hx1 - xa, 0.2, hz0 - za))  # slab west of the well, north of it
		_hbox(body, xf, Vector3((xa + hx1) / 2.0, st - 0.1, (hz1 + zb) / 2.0), Vector3(hx1 - xa, 0.2, zb - hz1))  # and south of it

func _hbox(body: StaticBody3D, xf: Transform3D, c: Vector3, sz: Vector3) -> void:
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = sz; cs.shape = bs
	cs.transform = xf * Transform3D(Basis.IDENTITY, c); body.add_child(cs)

func _houses_end(hx: Dictionary) -> void:
	if hx.is_empty(): return
	var ff = get_parent().get("far_field")
	for k in hx.mm:
		var src: MeshInstance3D = hx.mm[k]; var arr: Array = hx.xf[k]
		if arr.is_empty(): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = src.mesh; mm.instance_count = arr.size()
		for i in arr.size(): mm.set_instance_transform(i, arr[i])
		var mmi := MultiMeshInstance3D.new(); mmi.name = "WestHouses_" + k; mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mmi)
		if ff != null: ff.far_nodes.append([mmi, 1.5])

# thin box slab along a ramp line (local from/to + width), top surface on the line
func _ramp(body: StaticBody3D, xf: Transform3D, a: Vector3, b: Vector3, w: float) -> void:
	var d := b - a
	var bas := Basis.looking_at(d.normalized(), Vector3.UP)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(w, 0.12, d.length()); cs.shape = bs
	cs.transform = xf * Transform3D(bas, (a + b) * 0.5 - bas.y * 0.06); body.add_child(cs)

# Hotaru fishing harbour v2 (data/west_harbour_v2.json): quay on the shore, colliders for deck and structures only (no water colliders), land ramp and steps as ramps.
func _harbour() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/west_harbour_v2.json"))
	var ps = load("res://assets/models/harbour/%s.glb" % d.model)
	if ps == null: return
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(d.yaw))), Vector3(d.pos[0], d.pos[1], d.pos[2]))
	var inst: Node3D = (ps as PackedScene).instantiate(); inst.name = "WestHarbour"; inst.transform = xf; add_child(inst)
	var ff = get_parent().get("far_field")
	for g in inst.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if ff != null: ff.far_nodes.append([g, 3.0])
	var body := StaticBody3D.new(); body.name = "WestHarbourBody"; add_child(body)
	for b in d.colliders: _hbox(body, xf, Vector3(b.c[0], b.c[1], b.c[2]), Vector3(b.s[0], b.s[1], b.s[2]))
	for r in d.ramps: _ramp(body, xf, Vector3(r.from[0], r.from[1], r.from[2]), Vector3(r.to[0], r.to[1], r.to[2]), float(r.width))

# Hotaru boat ramp (data/west_boat_ramp.json): concrete slipway on the west beach, head on the land edge, slab running out into the water.
func _boat_ramp() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/west_boat_ramp.json"))
	var ps = load("res://assets/models/harbour/%s.glb" % d.model)
	if ps == null: return
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(d.yaw))), Vector3(d.pos[0], d.pos[1], d.pos[2]))
	var inst: Node3D = (ps as PackedScene).instantiate(); inst.name = "WestBoatRamp"; inst.transform = xf; add_child(inst)
	var ff = get_parent().get("far_field")
	for g in inst.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if ff != null: ff.far_nodes.append([g, 3.0])
	var body := StaticBody3D.new(); body.name = "WestBoatRampBody"; add_child(body)
	for b in d.colliders: _hbox(body, xf, Vector3(b.c[0], b.c[1], b.c[2]), Vector3(b.s[0], b.s[1], b.s[2]))
	for r in d.ramps: _ramp(body, xf, Vector3(r.from[0], r.from[1], r.from[2]), Vector3(r.to[0], r.to[1], r.to[2]), float(r.width))

# Hotaru wv_forest v2 (data/west_forest.json): 60 m patches on the forest lot, mesh as trimesh so the mound and the trunks are solid as drawn.
func _forest() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/west_forest.json"))
	var ps = load("res://assets/models/forest/%s.glb" % d.model)
	if ps == null: return
	var ff = get_parent().get("far_field")
	for pl in d.placements:
		var inst: Node3D = (ps as PackedScene).instantiate()
		inst.name = "WestForest_%d_%d" % [int(pl[0]), int(pl[1])]
		inst.position = Vector3(pl[0], float(d.get("y", 0.0)), pl[1]); inst.rotation_degrees.y = float(pl[2])
		add_child(inst)
		for g in inst.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if ff != null: ff.far_nodes.append([g, 3.0])
		var mi := inst as MeshInstance3D
		if mi == null:
			for m2 in inst.find_children("*", "MeshInstance3D", true, false): mi = m2; break
		if mi != null: mi.create_trimesh_collision()

# Hotaru mtn_seam_blend_50 v2 (data/west_seam_blend.json): a ridge that eases the tunnel cover chain's north and south edges onto the flat green strip.
func _seam_blend() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/west_seam_blend.json"))
	var ps = load("res://assets/models/highway/%s.glb" % d.model)
	if ps == null: return
	var body := StaticBody3D.new(); body.name = "SeamBlendBody"; add_child(body)
	var ff = get_parent().get("far_field")
	for pl in d.placements:
		var inst: Node3D = (ps as PackedScene).instantiate()
		inst.name = "SeamBlend_%d_%d" % [int(pl[0]), int(pl[1])]
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(pl[2]))), Vector3(pl[0], 0.0, pl[1]))
		inst.transform = xf; add_child(inst)
		for g in inst.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if ff != null: ff.far_nodes.append([g, 4.0])
		for b in d.colliders: _hbox(body, xf, Vector3(b.c[0], b.c[1], b.c[2]), Vector3(b.s[0], b.s[1], b.s[2]))
