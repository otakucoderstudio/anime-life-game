extends Node3D
# One interior room (Hotaru GLB + collider boxes from colliders.json). Built far from the street at room_org.
# Rules from STREET-SYSTEM / COLLIDERS: origin = floor centre, door on the -Z wall, lighting 0.8 / 0.5 / 0.75.
const FILES := {
	"cafe": "res://assets/models/interiors_v3/interior_cafe_v3.glb",
	"library": "res://assets/models/interiors_v3/interior_library_v3.glb",
	"metro": "res://assets/models/interiors_v3/interior_metro_station_v3.glb",
	"konbini": "res://assets/models/interiors/interior_konbini.glb",
}
var kind: String
var hx := 3.0
var hz := 3.0
var door_x := 0.0

func build(k: String, spec: Dictionary, colliders: Dictionary) -> bool:
	kind = k
	hx = spec.hx; hz = spec.hz; door_x = spec.door_x
	var ps = load(FILES.get(k, ""))
	if ps == null:
		push_warning("no interior model for " + k); return false
	add_child(ps.instantiate())
	_solid(Vector3(0, -0.5, 0), Vector3(hx * 2 + 6, 1, hz * 2 + 6))
	# four walls, 3 m high, placed just outside the inner half size
	_solid(Vector3(0, 1.5, -hz - 0.5), Vector3(hx * 2 + 2, 3, 1))
	_solid(Vector3(0, 1.5, hz + 0.5), Vector3(hx * 2 + 2, 3, 1))
	_solid(Vector3(-hx - 0.5, 1.5, 0), Vector3(1, 3, hz * 2))
	_solid(Vector3(hx + 0.5, 1.5, 0), Vector3(1, 3, hz * 2))
	if colliders.has(k):
		for b in colliders[k].boxes:
			_solid(Vector3(b.center[0], b.center[1], b.center[2]), Vector3(b.size[0], b.size[1], b.size[2]))
	var o := OmniLight3D.new(); o.position = Vector3(0, 3.4, 0); o.light_energy = 0.75; o.omni_range = maxf(hx, hz) * 1.7
	add_child(o)
	return true

func _solid(c: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = size; cs.shape = bs; body.add_child(cs); add_child(body); body.position = c

func spawn_point() -> Vector3:
	return global_position + Vector3(door_x, 0.1, -hz + 1.3)
