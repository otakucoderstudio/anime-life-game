extends Node
# ANALOG PACE: measured speeds from the real controller, one row per stick deflection.
const PlayerScript := preload("res://player/player.gd")

class Stub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false

var w: Node3D
var pl: CharacterBody3D
var stub: Stub

func _ready() -> void:
	w = Node3D.new(); add_child(w)
	var g := StaticBody3D.new(); g.collision_layer = 1; g.collision_mask = 0
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400); cs.shape = bs; cs.position = Vector3(0, -0.5, 0)
	g.add_child(cs); w.add_child(g)
	pl = PlayerScript.new(); w.add_child(pl)
	stub = Stub.new(); w.add_child(stub); pl.touch = stub
	for i in 8: await get_tree().physics_frame
	print("PACE dt %.5f  WALK_SPEED %.4f  SPEED %.4f  zone %.2f" % [1.0/60.0, pl.WALK_SPEED, pl.SPEED, pl.STICK_WALK_ZONE])
	print("PACE %6s %10s %10s %10s" % ["deflect", "curve", "measured", "km/h"])
	for mag in [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]:
		pl.teleport(Vector3(0, 0.05, 0)); stub.move = Vector2.ZERO
		for i in 20: await get_tree().physics_frame
		stub.move = Vector2(0, -mag)
		for i in 12: await get_tree().physics_frame
		var p0: Vector3 = pl.global_position
		var t0 := 0.0
		for i in 120:
			await get_tree().physics_frame
			t0 += get_physics_process_delta_time()
		var p1: Vector3 = pl.global_position
		var sp := Vector2(p1.x - p0.x, p1.z - p0.z).length() / t0
		print("PACE %6.2f %10.4f %10.4f %10.2f" % [mag, pl._pace_for(mag), sp, sp * 3.6])
	stub.move = Vector2.ZERO
	pl.teleport(Vector3(0, 0.05, 0)); stub.sprint = true
	for i in 20: await get_tree().physics_frame
	stub.move = Vector2(0, -1)
	for i in 12: await get_tree().physics_frame
	var q0: Vector3 = pl.global_position
	var ts := 0.0
	for i in 120:
		await get_tree().physics_frame
		ts += get_physics_process_delta_time()
	var q1: Vector3 = pl.global_position
	var ss := Vector2(q1.x - q0.x, q1.z - q0.z).length() / ts
	print("PACE sprint 1.00 measured %.4f m/s (%.2f km/h)" % [ss, ss * 3.6])
	get_tree().quit(0)
