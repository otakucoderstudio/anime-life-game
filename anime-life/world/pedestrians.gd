extends Node3D
# A handful of people on the Main Street pavements, so the street is not empty. Not a crowd and not AI: each one walks
# a fixed path at a fixed speed, turns to face the way it is going, and turns round at the end of its path.
# Main Street (data/district.json, axis z at x 0) has its pavement 6.9 to 12.3 m off the centre line at 0.35 m high,
# so the walking lines sit at x = +-9.6. Paths stay on one pavement, so nothing walks through a wall or over the kerb.
const PAVEMENT_Y := 0.35
const WALK := 1.25            # m/s, an unhurried walk
const TURN := 3.2             # rad/s
const REACH := 0.35           # how close counts as arrived
const CULL := 55.0            # metres from the camera: past this a body is a few pixels, so it stops being drawn and posed
const MODELS := ["v5", "v3", "hero", "female"]
# [x, z] waypoints along the pavements. Every path runs out and back, so each one turns at both ends.
const PATHS := [
	[[9.6, -6.0], [9.6, -36.0]],
	[[9.6, -44.0], [9.6, -96.0]],
	[[-9.6, -12.0], [-9.6, -60.0]],
	[[-9.6, -66.0], [-9.6, -104.0]],
	[[9.6, -20.0], [9.6, -34.0]],
	[[-9.6, -80.0], [-9.6, -98.0]],
]
var peds: Array = []

# How many of the paths are walked at each quality tier. The bodies are skinned meshes and three of them in frame cost
# real frame time on a weak phone, so the lowest tiers walk fewer of the paths rather than all of them.
const TIER_COUNT := [4, 5, 6, 6]

func _ready() -> void:
	var cap: int = TIER_COUNT[clampi(Quality.tier, 0, TIER_COUNT.size() - 1)]
	for i in mini(PATHS.size(), cap):
		var ch = load("res://actors/character.gd").new()
		add_child(ch)
		if not ch.setup(1.0, MODELS[i % MODELS.size()]):
			ch.queue_free()
			continue
		var path: Array = PATHS[i]
		var start: Vector3 = _pt(path[0])
		ch.global_position = start
		ch.rotation.y = _face(start, _pt(path[1]))
		peds.append({"node": ch, "path": path, "i": 1, "dir": 1, "speed": WALK * (0.85 + 0.3 * float(i % 3))})

func _pt(a: Array) -> Vector3:
	return Vector3(float(a[0]), PAVEMENT_Y, float(a[1]))

func _face(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)

func _physics_process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	for p in peds:
		var ch: Node3D = p.node
		var near: bool = cam == null or ch.global_position.distance_to(eye) < CULL
		if ch.visible != near: ch.visible = near
		if not near: continue
		var path: Array = p.path
		var target: Vector3 = _pt(path[int(p.i)])
		var to: Vector3 = target - ch.global_position
		to.y = 0.0
		ch.rotation.y = lerp_angle(ch.rotation.y, _face(Vector3.ZERO, to), clampf(TURN * dt, 0.0, 1.0))
		var step: float = float(p.speed) * dt
		if to.length() <= maxf(step, REACH):
			ch.global_position = target
			p.i = int(p.i) + int(p.dir)
			if int(p.i) >= path.size():
				p.dir = -1
				p.i = path.size() - 2
			elif int(p.i) < 0:
				p.dir = 1
				p.i = 1
		else:
			ch.global_position += to.normalized() * step
		ch.animate(float(p.speed), dt)
