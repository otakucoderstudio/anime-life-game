extends Node3D
# Night street lamps for the core streets (Hotaru night-glow set v1: street_arc_6m, one model with an emissive head node EM_arc_head).
# Cheap by design for the Honor X6c: no real lights. The head glows by raising the shared emissive material at night, and a flat additive "glow pool"
# card under each lamp fakes the light on the road. Per 100 m cell: one MultiMesh per model node plus one for the glow cards. Cells far from the player are culled by visibility range.
const GLB := "res://assets/models/nightglow/street_arc_6m.glb"
const DATA := "res://data/district.json"
const SPACING := 26.0
const OFF := 8.4        # pole distance from the road centre line (sidewalk, 1.5 m behind the curb strip)
const CELL := 200.0
const VIS := 50.0
var emis_mats: Array = []
var glow_mat: StandardMaterial3D
var pool_nodes: Array = []
var lamps := 0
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
				if at >= o0 - 8.0 and at <= o1 + 8.0 and absf(p - float(o.at)) < 11.0: near = true; break
			if not near:
				var side := 1.0 if (k % 2 == 0) else -1.0
				var pos := Vector2(at + side * OFF, p) if alongz else Vector2(p, at + side * OFF)
				var yaw: float
				if alongz: yaw = 180.0 if side > 0.0 else 0.0
				else: yaw = 90.0 if side > 0.0 else -90.0
				var key := Vector2i(int(floor(pos.x / CELL)), int(floor(pos.y / CELL)))
				if not cells.has(key): cells[key] = []
				cells[key].append([pos.x, pos.y, yaw])
				lamps += 1
			p += SPACING; k += 1
	for key in cells:
		var l: Array = cells[key]
		for pt in parts:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = pt[0]; mm.instance_count = l.size()
			for i in l.size(): mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(l[i][2])), Vector3(l[i][0], 0.0, l[i][1])) * (pt[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = VIS; add_child(mmi)
		var gm := MultiMesh.new(); gm.transform_format = MultiMesh.TRANSFORM_3D; gm.mesh = pool; gm.instance_count = l.size()
		for i in l.size():
			var yaw_r := deg_to_rad(l[i][2])
			var reach := Vector3(cos(yaw_r), 0.0, -sin(yaw_r)) * 1.5
			gm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(l[i][0], 0.13, l[i][1]) + reach))
		var gmi := MultiMeshInstance3D.new(); gmi.multimesh = gm; gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gmi.visibility_range_end = VIS; add_child(gmi); pool_nodes.append(gmi)
	set_hour(12.0)

# 0 by day; fades in from 18:00 and out by 06:00 (same window as the far-field lamps)
func set_hour(h: float) -> void:
	var e := 0.0
	if h >= 19.0 or h < 5.0: e = 1.0
	elif h >= 18.0: e = h - 18.0
	elif h >= 5.0 and h < 6.0: e = 6.0 - h
	if absf(e - _on) < 0.01: return
	_on = e
	for m in emis_mats: (m as StandardMaterial3D).emission_energy_multiplier = 4.0 * e
	glow_mat.albedo_color = Color(1, 1, 1, e)
	for n in pool_nodes: (n as Node3D).visible = e > 0.01
