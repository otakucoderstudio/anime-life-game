extends Node3D
# A handful of people on the Main Street pavements, so the street is not empty. Not a crowd and not AI: each one walks
# a fixed path at a fixed speed, turns to face the way it is going, and turns round at the end of its path.
# Main Street (data/district.json, axis z at x 0) has its pavement 6.9 to 12.3 m off the centre line at 0.35 m high,
# so the walking lines sit at x = +-9.6. Paths stay on one pavement, so nothing walks through a wall or over the kerb.
# How many walk is the player's setting (Quality.people, settings screen): -1 follows the quality tier, 0 to 3 is his
# own pick. Zero frees the bodies rather than hiding them, so the slowest phone gets its frames back.
const PAVEMENT_Y := 0.35
const WALK := 1.25            # m/s, an unhurried walk
const TURN := 3.2             # rad/s
const REACH := 0.35           # how close counts as arrived
const CULL := 55.0            # metres from the camera: past this a body is a few pixels, so it stops being drawn and posed
# Only the two models that paint in colour. v5 and v3 carry no texture and paint the body from their vertex
# colours, and that path works. hero and female take the textured path in character.gd, which currently samples
# white, so cycling them puts blank mannequins on the street. Put them back once that path renders.
const MODELS := ["v5", "v3"]
# [x, z] waypoints along the pavements. Every path runs out and back, so each one turns at both ends.
const PATHS := [
	[[9.6, -6.0], [9.6, -36.0]],
	[[9.6, -44.0], [9.6, -96.0]],
	[[-9.6, -12.0], [-9.6, -60.0]],
	[[-9.6, -66.0], [-9.6, -104.0]],
	[[9.6, -20.0], [9.6, -34.0]],
	[[-9.6, -80.0], [-9.6, -98.0]],
]
# How many paths are walked at each quality tier when the player has not picked a number himself.
const TIER_COUNT := [1, 2, 4, 6]
# The player's pick is a label index (none, few, normal, many), not a count. Before this the index was used as the
# count, so "many" put three bodies on the street and "normal" two.
const PICK_COUNT := [0, 2, 4, 6]

var peds: Array = []          # one dictionary per walking body, in path order

func _ready() -> void:
	Quality.people_changed.connect(_apply)
	_apply()

# The count in force: the player's pick if he has made one, otherwise the quality tier's.
func want() -> int:
	var n: int
	if Quality.people >= 0:
		n = PICK_COUNT[clampi(Quality.people, 0, PICK_COUNT.size() - 1)]
	else:
		n = TIER_COUNT[clampi(Quality.tier, 0, TIER_COUNT.size() - 1)]
	return clampi(n, 0, PATHS.size())

func _apply() -> void:
	var n: int = want()
	# free the bodies past the count: the point of "none" is that they cost nothing, so they must not stay in the tree
	while peds.size() > n:
		var p: Dictionary = peds.pop_back()
		var ch: Node = p.node
		ch.get_parent().remove_child(ch)
		ch.queue_free()
	while peds.size() < n:
		var before := peds.size()
		_spawn(peds.size())
		# a body whose model fails to load must not spin this loop forever
		if peds.size() == before: break
	# a body that was hidden by the distance cull must come back at the right place when it is re-enabled
	for p in peds:
		(p.node as Node3D).visible = true

func _spawn(i: int) -> void:
	var ch = load("res://actors/character.gd").new()
	add_child(ch)
	if not ch.setup(1.0, MODELS[i % MODELS.size()]):
		ch.queue_free()
		return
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
	if peds.is_empty(): return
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
