extends SceneTree
# STEP-UP, measured on the real player controller (player/player.gd), not a stand-in capsule.
# Each obstacle is a box whose top is a known height above the ground; the player walks at it for 2.5 s and we
# report the feet height he ends on and how far he got. Climbed = feet on the top. Blocked = feet on the ground.
const PlayerScript := preload("res://player/player.gd")

class Stub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false

var w: Node3D
var pl: CharacterBody3D
var stub: Stub

const CASES := [
	{"n": "riser 0.208", "h": 0.208},
	{"n": "threshold 0.02", "h": 0.02},
	{"n": "sidewalk 0.35", "h": 0.35},
	{"n": "curb strip 0.50", "h": 0.50},
	{"n": "crate 0.42", "h": 0.42},
	{"n": "crate 0.45", "h": 0.45},
	{"n": "bed 0.55", "h": 0.55},
	{"n": "counter 0.90", "h": 0.90},
	{"n": "wall 0.86", "h": 0.86},
]

func _initialize():
	w = Node3D.new(); root.add_child(w)
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400))     # ground, top at y 0
	pl = PlayerScript.new(); w.add_child(pl)
	stub = Stub.new(); w.add_child(stub); pl.touch = stub
	await physics_frame
	for i in 5: await physics_frame
	var indoor := OS.get_environment("ET_INDOOR") == "1"
	pl.indoor = indoor
	print("STEP player: capsule r %.3f h %.3f, indoor %s, step_max %s" % [0.3 / 1.12, 1.7 / 1.12, str(indoor), str(pl.step_max if "step_max" in pl else "none")])
	for i in CASES.size():
		await _try(i, CASES[i]["n"], CASES[i]["h"])
	await _alley()
	quit()

func _box(c: Vector3, s: Vector3) -> void:
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = s; cs.shape = bs; b.add_child(cs); b.collision_layer = 1; b.collision_mask = 0
	w.add_child(b); b.global_position = c

func _try(i: int, name: String, h: float) -> void:
	var x := i * 20.0
	_box(Vector3(x, h * 0.5, 0), Vector3(6, h, 6))      # the obstacle: top at y = h, face at z = +3
	pl.teleport(Vector3(x, 0.05, 4.6))
	stub.move = Vector2.ZERO
	for k in 12: await physics_frame
	var l0: int = pl._lifts
	stub.move = Vector2(0, -1)
	var maxf := 0.0
	var crossed := false
	for k in 140:
		await physics_frame
		maxf = maxf(maxf, pl.global_position.y)
		if pl.global_position.z < 2.55: crossed = true; break
	var feet: float = pl.global_position.y
	var verdict := "BLOCKED"
	if crossed and feet > h - 0.06: verdict = "CLIMBED"
	elif crossed and feet < h - 0.06: verdict = "PASSED THROUGH/OVER (max feet %.3f)" % maxf
	print("STEP %-16s top %.3f -> feet %.3f at z %.2f, max feet %.3f, lifts %d  %s" % [name, h, feet, pl.global_position.z, maxf, pl._lifts - l0, verdict])
	stub.move = Vector2.ZERO
	for k in 8: await physics_frame

func _alley() -> void:
	var x := 200.0
	_box(Vector3(x + 0.48, 1.0, -4.0), Vector3(0.1, 2.0, 10))   # wall at x +0.48
	_box(Vector3(x - 0.48, 1.0, -4.0), Vector3(0.1, 2.0, 10))   # wall at x -0.48: 0.86 m clear between them
	pl.teleport(Vector3(x, 0.05, 2.0))
	stub.move = Vector2.ZERO
	for k in 12: await physics_frame
	stub.move = Vector2(0, -1)
	var z0: float = pl.global_position.z
	for k in 120: await physics_frame
	print("STEP alley 0.86   -> travelled %.2f m, z %.2f (started %.2f), feet %.3f" % [z0 - pl.global_position.z, pl.global_position.z, z0, pl.global_position.y])
	stub.move = Vector2.ZERO
