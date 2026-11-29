extends Node3D
# One interior room (Hotaru GLB + collider boxes from colliders.json). Built far from the street at room_org.
# Rules from STREET-SYSTEM / COLLIDERS: origin = floor centre, door on the -Z wall, lighting 0.8 / 0.5 / 0.75.
const FILES := {
	"boutique": "res://assets/models/interiors_v3/interior_boutique_v1.glb",
	"cafe": "res://assets/models/interiors_v3/interior_cafe_v31.glb",
	"library": "res://assets/models/interiors_v3/interior_library_v3.glb",
	"metro": "res://assets/models/interiors_v3/interior_metro_station_v3.glb",
	"konbini": "res://assets/models/interiors/interior_konbini.glb",
	"supermarket": "res://assets/models/interiors_v3/interior_supermarket_v1.glb",
}
var kind: String
var hx := 3.0
var hz := 3.0
var door_x := 0.0

func build(k: String, spec: Dictionary, colliders: Dictionary) -> bool:
	kind = k
	hx = spec.hx; hz = spec.hz; door_x = spec.door_x
	if FILES.has(k):
		add_child(load(FILES[k]).instantiate())
	else:
		_placeholder(k)
	_solid(Vector3(0, -0.5, 0), Vector3(hx * 2 + 6, 1, hz * 2 + 6))
	# four walls, 3 m high, placed just outside the inner half size
	_solid(Vector3(0, 1.5, -hz - 0.5), Vector3(hx * 2 + 2, 3, 1))
	_solid(Vector3(0, 1.5, hz + 0.5), Vector3(hx * 2 + 2, 3, 1))
	_solid(Vector3(-hx - 0.5, 1.5, 0), Vector3(1, 3, hz * 2))
	_solid(Vector3(hx + 0.5, 1.5, 0), Vector3(1, 3, hz * 2))
	if colliders.has(k):
		for b in colliders[k].boxes:
			if String(b.id).ends_with("_pit"): continue  # metro track pit already lies outside the walkable bounds
						# Hotaru v1.1: only chairs and stools (0.40 m boxes) may shrink, to about 0.25 m
			var sx: float = float(b.size[0]); var sz: float = float(b.size[2])
			if sx <= 0.46 and sz <= 0.46:
				sx = 0.25; sz = 0.25
			# TEMPORARY: the cafe aisles are too tight even with that (only 23% reachable). Shrink every box 0.15 per side until Hotaru's cafe v3.1 (0.8 m aisle) arrives.
			if k in TIGHT:
				sx = maxf(float(b.size[0]) - 0.3, 0.1); sz = maxf(float(b.size[2]) - 0.3, 0.1)
			_solid(Vector3(b.center[0], b.center[1], b.center[2]), Vector3(sx, b.size[1], sz))
	var o := OmniLight3D.new(); o.position = Vector3(0, 3.4, 0); o.light_energy = 0.75; o.omni_range = maxf(hx, hz) * 1.7
	add_child(o)
	return true

func _solid(c: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = size; cs.shape = bs; body.add_child(cs); add_child(body); body.position = c

# rooms whose v1.1 boxes leave unreachable pockets (cafe: only 23% reachable): every box shrunk 0.15 per side until Hotaru sends the cafe v3.1 with a 0.8 m aisle
const TIGHT := []
# spawn offset from the door x, per room (none needed now that colliders v1.1 split konbini_16)
const SPAWN_DX := {}
func spawn_point() -> Vector3:
	return global_position + Vector3(door_x + SPAWN_DX.get(kind, 0.0), 0.1, -hz + 0.7)

# Plain labelled box room for buildings whose Hotaru interior has not arrived yet. No furniture, no design.
func _placeholder(k: String) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color(0.78, 0.78, 0.82)
	var x0 := -hx; var x1 := hx; var z0 := -hz; var z1 := hz; var y1 := 3.0
	var v := [Vector3(x0,0,z0), Vector3(x1,0,z0), Vector3(x1,0,z1), Vector3(x0,0,z1), Vector3(x0,y1,z0), Vector3(x1,y1,z0), Vector3(x1,y1,z1), Vector3(x0,y1,z1)]
	# inside faces: floor and 4 walls, wound to face the room
	var faces := [[0,3,2,1], [0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7]]
	for f in faces:
		var a: Vector3 = v[f[0]]; var b: Vector3 = v[f[1]]; var d: Vector3 = v[f[2]]
		st.set_color(c)
		st.set_normal((b - a).cross(d - b).normalized())
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[f[i]])
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m; add_child(mi)
	var l := Label3D.new(); l.text = "PLACEHOLDER\n" + k; l.font_size = 96; l.pixel_size = 0.01
	l.position = Vector3(0, 1.6, hz - 0.05); l.rotation_degrees.y = 180; l.modulate = Color(0.2, 0.2, 0.25)
	add_child(l)
