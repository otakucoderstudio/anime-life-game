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
		_flat("SeaBed_" + String(k), r[0] - 60.0 if k == "west" else r[0], r[1] if k == "west" else r[1] + 60.0, -250.0, -190.0, -3.0, sm)
		_flat("Sea_" + String(k), r[0] - 60.0 if k == "west" else r[0], r[1] if k == "west" else r[1] + 60.0, -250.0, -190.0, -0.35, wm)
	_highway()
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

# invisible walls at the outer edge (the old core perimeter in main.gd is removed so the zones are walkable) plus a sea wall along the new shores
func _perimeter() -> void:
	var b := StaticBody3D.new(); b.name = "ZonePerimeter"; add_child(b)
	var t := 4.0; var hh := 60.0
	var x0: float = world[0]; var x1: float = world[1]; var z0: float = world[2]; var z1: float = world[3]
	var specs := [
		[(x0 + x1) / 2.0, z1 + t / 2.0, x1 - x0 + 2 * t, t], [x0 - t / 2.0, (z0 + z1) / 2.0, t, z1 - z0 + 2 * t], [x1 + t / 2.0, (z0 + z1) / 2.0, t, z1 - z0 + 2 * t],
		[(x0 + -340.0) / 2.0, -197.0, -340.0 - x0, 2.0], [(450.0 + x1) / 2.0, -197.0, x1 - 450.0, 2.0],   # sea walls west and east
	]
	for s in specs:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(s[2], hh, s[3]); cs.shape = bs
		cs.position = Vector3(s[0], hh * 0.5 - 20.0, s[1]); b.add_child(cs)
