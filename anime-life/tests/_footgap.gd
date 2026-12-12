extends Node
# Proofs for the foot-gap offset: per-frame motion of the drawn feet, and the residual gap on flat ground and after a climb.
const PlayerScript := preload("res://player/player.gd")
class Stub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false
var pl: CharacterBody3D
var stub: Stub
func surface_y() -> float:
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, 0.02, 0), pl.global_position - Vector3(0, 0.30, 0))
	q.exclude = [pl.get_rid()]
	var h: Dictionary = space.intersect_ray(q)
	return (h["position"] as Vector3).y if not h.is_empty() else -99.0
func _ready() -> void:
	var w := Node3D.new(); add_child(w)
	var g := StaticBody3D.new(); g.collision_layer = 1; g.collision_mask = 0
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(200, 1, 200); cs.shape = bs; cs.position = Vector3(0, -0.5, 0)
	g.add_child(cs); w.add_child(g)
	# one step, 0.195 high, 3 m wide, at x +2
	var step := StaticBody3D.new(); step.collision_layer = 1; step.collision_mask = 0
	var scs := CollisionShape3D.new(); var sbs := BoxShape3D.new()
	sbs.size = Vector3(3.0, 0.195, 3.0); scs.shape = sbs; scs.position = Vector3(2.0, 0.0975, 0.0)
	step.add_child(scs); w.add_child(step)
	pl = PlayerScript.new(); w.add_child(pl)
	pl.set_third_person(true)
	stub = Stub.new(); w.add_child(stub); pl.touch = stub
	for i in 30: await get_tree().physics_frame
	# A: settled on flat ground
	var sy := surface_y()
	print("GAP A flat settled: surface %.6f origin %.6f gap %.6f drawn feet %.6f (body y %.6f)" % [sy, pl.global_position.y, pl.global_position.y - sy, pl.body.global_position.y, pl.body.position.y])
	# B: walk on flat ground, per-frame change of the drawn feet
	var prev: float = pl.body.global_position.y
	var prevo: float = pl.body.position.y
	var prevp: float = pl.global_position.y
	var maxstep := 0.0
	var maxoff := 0.0
	var maxorig := 0.0
	var nbig := 0
	var sumabs := 0.0
	var ymax := -999.0
	var ymin := 999.0
	stub.move = Vector2(0, -1)
	for i in 120:
		await get_tree().physics_frame
		var y: float = pl.body.global_position.y
		maxstep = maxf(maxstep, absf(y - prev)); prev = y
		maxoff = maxf(maxoff, absf(pl.body.position.y - prevo)); prevo = pl.body.position.y
		maxorig = maxf(maxorig, absf(pl.global_position.y - prevp)); prevp = pl.global_position.y
		if absf(pl.global_position.y - prevp) > 0.003: nbig += 1
		sumabs += absf(pl.global_position.y - prevp)
		ymax = maxf(ymax, pl.global_position.y); ymin = minf(ymin, pl.global_position.y)
	stub.move = Vector2.ZERO
	print("GAP B flat walk 120 frames: drawn feet MAX SINGLE-FRAME change %.6f m (offset part %.6f, body origin part %.6f)" % [maxstep, maxoff, maxorig])
	print("GAP B detail: origin per-frame changes over 3 mm: %d of 120; sum of absolute changes %.6f m; range of origin y %.6f m" % [nbig, sumabs, ymax - ymin])
	# C: climb the step, then settle on it
	pl.teleport(Vector3(0.5, 0.05, 0.0))
	for i in 20: await get_tree().physics_frame
	prev = pl.body.global_position.y; maxstep = 0.0; prevo = pl.body.position.y; maxoff = 0.0
	stub.move = Vector2(1, 0)
	for i in 150:
		await get_tree().physics_frame
		var y2: float = pl.body.global_position.y
		maxstep = maxf(maxstep, absf(y2 - prev)); prev = y2
		maxoff = maxf(maxoff, absf(pl.body.position.y - prevo)); prevo = pl.body.position.y
	stub.move = Vector2.ZERO
	for i in 60: await get_tree().physics_frame
	var sy2 := surface_y()
	print("GAP C climb: drawn feet max per-frame %.6f m (offset part %.6f); after settling on the step: surface %.6f origin %.6f gap %.6f offset %.6f drawn feet above surface %.6f" % [maxstep, maxoff, sy2, pl.global_position.y, pl.global_position.y - sy2, pl._foot_off, pl.body.global_position.y - sy2])
	# D: across a door threshold - a 0.06 step up, then level, with the body carried over the discontinuity
	var th := StaticBody3D.new(); th.collision_layer = 1; th.collision_mask = 0
	var tcs := CollisionShape3D.new(); var tbs := BoxShape3D.new()
	tbs.size = Vector3(6.0, 0.06, 6.0); tcs.shape = tbs; tcs.position = Vector3(6.0, 0.03, 0.0)
	th.add_child(tcs); w.add_child(th)
	pl.teleport(Vector3(3.6, 0.05, 0.0))
	for i in 30: await get_tree().physics_frame
	var prevy: float = pl.body.global_position.y
	var prevo2: float = pl.body.position.y
	var maxy := 0.0
	var maxo := 0.0
	stub.move = Vector2(1, 0)
	for i in 200:
		await get_tree().physics_frame
		maxy = maxf(maxy, absf(pl.body.global_position.y - prevy)); prevy = pl.body.global_position.y
		maxo = maxf(maxo, absf(pl.body.position.y - prevo2)); prevo2 = pl.body.position.y
	stub.move = Vector2.ZERO
	for i in 60: await get_tree().physics_frame
	var sy3 := surface_y()
	print("GAP D threshold: drawn feet max single-frame %.6f m (offset part %.6f); settled on the far side: surface %.6f origin %.6f gap %.6f offset %.6f drawn feet above surface %.6f" % [maxy, maxo, sy3, pl.global_position.y, pl.global_position.y - sy3, pl._foot_off, pl.body.global_position.y - sy3])
	get_tree().quit(0)
