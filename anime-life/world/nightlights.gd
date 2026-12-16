extends Node3D
# Night street lamps for the core streets (Hotaru night-glow set v1: street_arc_6m, one model with an emissive head node EM_arc_head).
# Cheap by design for the Honor X6c: no real lights. The head glows by raising the shared emissive material at night, and a flat additive "glow pool"
# card under each lamp fakes the light on the road. Per 100 m cell: one MultiMesh per model node plus one for the glow cards. Cells far from the player are culled by visibility range.
const GLB := "res://assets/models/nightglow/street_arc_6m.glb"
const DATA := "res://data/district.json"
const SPACING := 26.0
const OFF := 8.4        # pole distance from the road centre line (sidewalk, 1.5 m behind the curb strip)
const CELL := 200.0
# THE LAMPS ARE THE STREET, and 50 m was the wrong cut. At 26 m spacing a 50 m range showed the one lamp beside you and
# then an empty pavement, so a straight avenue read as unlit in daylight and as two dots at night. The range now follows the
# quality tier's draw distance (70/110/160/240 m) like every other far node, so a lamp never outlives the building it stands
# in front of, and the cost scales with the tier instead of being a constant nobody can trade.
# REAL STREET LIGHT. The town has no GI, so an emissive lamp head brightens only itself: measured, hiding every arc lamp
# changes the 23:00 frame mean by 0.00 and only 11 pixels above 60. Six tight OmniLight3D nodes along the core street put
# light where the player actually walks, and the glow cards stay so the lamp still reads as a lamp. Six, not 37: the far
# ones contribute nothing to the frame and forward+ pays for every omni it has to shade.
const REAL_LIGHTS := 6
const REAL_LIGHT_ANCHOR := Vector2(8.6, -4.0)   # the camera's usual run on the core street
const REAL_LIGHT_MAX_D := 50.0
const REAL_LIGHT_RANGE := 16.0
const REAL_LIGHT_ENERGY := 1.8
const REAL_LIGHT_HEIGHT := 5.2
var street_lights: Array = []
var lamp_nodes: Array = []
func _lamp_range() -> float:
	return maxf(60.0, float(Quality.cfg().draw_dist))
# The pole and the glow pool do not cost the same. A pole is a few hundred triangles; the pool is a 13 x 13 m additive
# quad, so its cost is fill, not geometry, and at 160 m a night frame on the software renderer went from 285 to 473 ms
# worst frame. The pool stays at a block's length: past 70 m it lands on road you cannot tell apart from unlit road.
const POOL_VIS := 70.0
func apply_lamp_range() -> void:
	var r := _lamp_range()
	for n in lamp_nodes: (n as Node3D).visibility_range_end = r
	for n in pool_nodes: (n as Node3D).visibility_range_end = minf(r, POOL_VIS)
var emis_mats: Array = []
var glow_mat: StandardMaterial3D
var pool_nodes: Array = []
var lamps := 0
var lamp_pts: Array = []
var lanterns := 0
var lantern_mats: Array = []
var lantern_nodes: Array = []
var _on := -1.0

func build() -> void:
	var ps = load(GLB)
	if ps == null: push_error("nightlights: missing " + GLB); return
	var root_n: Node = ps.instantiate()
	var parts := []   # [mesh, local transform, is_emissive]
	for mi in root_n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf: Transform3D = m.transform
		var emissive := String(m.name).begins_with("EM_")
		if emissive:
			var mat: StandardMaterial3D = (m.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
			mat.emission_enabled = true; emis_mats.append(mat)
			var mesh2: Mesh = m.mesh.duplicate(); mesh2.surface_set_material(0, mat)
			parts.append([mesh2, xf, true])
		else:
			parts.append([m.mesh, xf, false])
	root_n.free()
	var gt := GradientTexture2D.new(); var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1, 0.78, 0.42, 0.75), Color(1, 0.7, 0.3, 0.0)]); gr.offsets = PackedFloat32Array([0.0, 1.0])
	gt.gradient = gr; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 64; gt.height = 64
	glow_mat = StandardMaterial3D.new(); glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; glow_mat.albedo_texture = gt; glow_mat.albedo_color = Color(1, 1, 1, 1); glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pool := PlaneMesh.new(); pool.size = Vector2(13, 13); pool.material = glow_mat
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var roads: Array = data.roads
	var cells := {}   # key -> [[x, z, yaw]]
	for r in roads:
		var a0: float = minf(float(r.from), float(r.to)); var a1: float = maxf(float(r.from), float(r.to))
		var at: float = r.at; var alongz: bool = r.axis == "z"
		var p := a0 + 12.0; var k := 0
		while p < a1 - 8.0:
			var near := false
			for o in roads:   # no lamp inside a junction
				if o == r or (o.axis == r.axis): continue
				var o0: float = minf(float(o.from), float(o.to)); var o1: float = maxf(float(o.from), float(o.to))
				# A LAMP ONLY HAS TO CLEAR THE CROSSING CARRIAGEWAY (13 m wide, so 6.5 m each side), not a 22 m window.
				# The wide window ate two consecutive lamps wherever two junctions sat 30 m apart and left a 78 m dark stretch
				# on the long avenue; 7 m keeps every lamp off the junction asphalt and off nothing else.
				if at >= o0 - 8.0 and at <= o1 + 8.0 and absf(p - float(o.at)) < 7.0: near = true; break
			if not near:
				var side := 1.0 if (k % 2 == 0) else -1.0
				var pos := Vector2(at + side * OFF, p) if alongz else Vector2(p, at + side * OFF)
				var yaw: float
				if alongz: yaw = 180.0 if side > 0.0 else 0.0
				else: yaw = 90.0 if side > 0.0 else -90.0
				var key := Vector2i(int(floor(pos.x / CELL)), int(floor(pos.y / CELL)))
				if not cells.has(key): cells[key] = []
				cells[key].append([pos.x, pos.y, yaw])
				lamp_pts.append(Vector2(pos.x, pos.y))
				lamps += 1
			p += SPACING; k += 1
	# SIX REAL LIGHTS, nearest to the camera's run, and nothing past 50 m.
	var cand: Array = lamp_pts.duplicate()
	cand.sort_custom(func(a, b): return (a as Vector2).distance_to(REAL_LIGHT_ANCHOR) < (b as Vector2).distance_to(REAL_LIGHT_ANCHOR))
	for i in mini(REAL_LIGHTS, cand.size()):
		var p2: Vector2 = cand[i]
		if p2.distance_to(REAL_LIGHT_ANCHOR) > REAL_LIGHT_MAX_D: break
		var o := OmniLight3D.new()
		o.position = Vector3(p2.x, REAL_LIGHT_HEIGHT, p2.y)
		o.light_color = Color(1.0, 0.78, 0.5)
		o.omni_range = REAL_LIGHT_RANGE
		o.omni_attenuation = 1.4
		o.light_energy = 0.0
		o.shadow_enabled = false
		o.visible = false
		add_child(o); street_lights.append(o)
	print("NIGHTLIGHTS lamps=%d real_lights=%d" % [lamps, street_lights.size()])
	for key in cells:
		var l: Array = cells[key]
		for pt in parts:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = pt[0]; mm.instance_count = l.size()
			for i in l.size(): mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(l[i][2])), Vector3(l[i][0], 0.0, l[i][1])) * (pt[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = _lamp_range(); add_child(mmi); lamp_nodes.append(mmi)
		var gm := MultiMesh.new(); gm.transform_format = MultiMesh.TRANSFORM_3D; gm.mesh = pool; gm.instance_count = l.size()
		for i in l.size():
			var yaw_r := deg_to_rad(l[i][2])
			var reach := Vector3(cos(yaw_r), 0.0, -sin(yaw_r)) * 1.5
			gm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(l[i][0], 0.13, l[i][1]) + reach))
		var gmi := MultiMeshInstance3D.new(); gmi.multimesh = gm; gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gmi.visibility_range_end = minf(_lamp_range(), POOL_VIS); add_child(gmi); pool_nodes.append(gmi)
	set_hour(12.0)
	if not Quality.changed.is_connected(apply_lamp_range): Quality.changed.connect(apply_lamp_range)

# 0 by day; fades in from 18:00 and out by 06:00 (same window as the far-field lamps)
func set_hour(h: float) -> void:
	var e := 0.0
	if h >= 19.0 or h < 5.0: e = 1.0
	elif h >= 18.0: e = h - 18.0
	elif h >= 5.0 and h < 6.0: e = 6.0 - h
	if absf(e - _on) < 0.01: return
	_on = e
	for m in emis_mats: (m as StandardMaterial3D).emission_energy_multiplier = 5.4 * e
	glow_mat.albedo_color = Color(1, 1, 1, e)
	for n in pool_nodes: (n as Node3D).visible = e > 0.01
	for m in lantern_mats: (m as StandardMaterial3D).emission_energy_multiplier = 1.0 * e
	for n in lantern_nodes: (n as Node3D).visible = e > 0.01
	for o in street_lights:
		(o as OmniLight3D).light_energy = REAL_LIGHT_ENERGY * e
		(o as OmniLight3D).visible = e > 0.01

# Wall lanterns (Hotaru wall_lantern_house.glb: body + EM_glow) beside the door of the small old-town/east-town houses. One body MultiMesh and one glow MultiMesh
# per 120 m cell, visible only within 38 m, and hidden by day so they cost 0 draws until the lamps come on.
const LAN_GLB := "res://assets/models/nightglow/wall_lantern_house.glb"
const LAN_CELL := 60.0
const LAN_VIS := 58.0
func build_lanterns(xfs: Array) -> void:
	var ps = load(LAN_GLB)
	if ps == null: push_error("nightlights: missing " + LAN_GLB); return
	var root_n: Node = ps.instantiate()
	var cells := {}
	for t in xfs:
		var tr: Transform3D = t
		var key := Vector2i(int(floor(tr.origin.x / LAN_CELL)), int(floor(tr.origin.z / LAN_CELL)))
		if not cells.has(key): cells[key] = []
		cells[key].append(tr)
	for mi in root_n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf: Transform3D = m.transform
		var emissive := String(m.name).begins_with("EM_")
		var mesh: Mesh = m.mesh
		if emissive:
			var mat: StandardMaterial3D = (m.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
			mat.emission_enabled = true; lantern_mats.append(mat)
			mesh = m.mesh.duplicate(); mesh.surface_set_material(0, mat)
		for key in cells:
			var l: Array = cells[key]
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = l.size()
			var cen := Vector3.ZERO
			for t in l: cen += (t as Transform3D).origin
			cen /= float(l.size())
			for i in l.size(): mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, -cen) * (l[i] as Transform3D) * xf)
			var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.position = cen; mmi.visibility_range_end = LAN_VIS; mmi.visible = false; add_child(mmi); lantern_nodes.append(mmi)
	root_n.free()
	lanterns = xfs.size()
	_on = -1.0
