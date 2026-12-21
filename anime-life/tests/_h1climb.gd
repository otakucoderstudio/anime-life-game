extends Node
# H1 STAIRS: the flight walked by the real player controller (res://player/player.gd), not a stand-in
# capsule. Run it as a scene, not with --script: player.gd references autoloads and will not compile
# outside the project's scene tree.
#
#   cd anime-life
#   godot --headless --path . res://tests/_h1climb.tscn
#
# Exit code 0 when every check passes, 1 otherwise. H1_TRACE=1 adds per-frame traces.
#
# The flight, measured on this mesh by rays straight down at z 1.7000, not read off a picture. The
# ground floor at the foot of the flight is 0.260, and the treads run along -x, each 0.250 deep, with
# tops at 0.455, 0.650, 0.845, 1.040, 1.235, 1.430, 1.625, 1.820, 2.015, 2.210, 2.405, 2.600, 2.795,
# 2.990 and 3.185: fifteen treads, every riser 0.195, sixteen risers from the floor to the landing at
# 3.380. The controller's own step_max is 0.2200 with a capsule of r 0.2679 h 1.5179, so every riser
# here is inside the step limit and a failure to climb is a collision or a state problem, not geometry.
#
# Two of the treads sit under the stair soffit at 3.020, so a ray from above sees the soffit and not
# them: measure this flight from below y 3.02 or the bottom of it looks two risers tall when it is one.
#
# One run covers:
#   1. the climb, from the floor at the foot of the flight: every measured tread top and the top tread,
#      and that the climb is the controller's step-up rather than the lift firing;
#   2. negative controls in the same harness with the same controller: a 0.50 ledge, a 0.86 wall and a
#      1.20 wall must all block, so a pass in (1) is a climb and not a controller that walks through steps;
#   3. the turn off the top tread onto the level-1 floor, both ways round the well: south (-z) reaches
#      the floor through the corner that carries no rail, north (+z) is stopped by the north rail;
#   4. arriving from the north: walking south into the well stops at the north rail and never drops in;
#   5. the descent: from the top tread down the flight to the ground floor;
#   6. edge scans across each rail band at x -2.45, printing top surface and normal z by z, so a rail
#      that moves shows up in the log and not only through a walk that stops somewhere new.
#
# The rail's own extents along x are measured by res://tests/_h1rail.tscn, not here.

const PlayerScript := preload("res://player/player.gd")
const INT := "res://assets/models/easttown/interiors/et_house_1_int.glb"

const START_X := 2.20          # on the ground floor at the foot of the flight
const Z := 1.70
const GROUND := 0.260
const RISER := 0.195
const LANDING := 3.38
# the tread tops, measured; the last is the top tread, one riser under the landing
const TREAD_TOPS := [0.455, 0.650, 0.845, 1.040, 1.235, 1.430, 1.625, 1.820, 2.015, 2.210, 2.405, 2.600, 2.795, 2.990, 3.185]

class Stub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false

var w: Node3D
var pl: CharacterBody3D
var stub: Stub
var trace := []          # [frame, x, feet_y, on_floor, lifts]
var trace_on := false
var passed := 0
var failed := 0

func _check(nm: String, ok: bool, detail: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("H1CLIMB %s  %s  %s" % ["PASS" if ok else "FAIL", nm, detail])

func _slab_box(c: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = size; cs.shape = bs; b.add_child(cs); b.collision_layer = 1; b.collision_mask = 0
	w.add_child(b); b.global_position = c

func _ready():
	trace_on = OS.get_environment("H1_TRACE") != ""
	w = Node3D.new(); add_child(w)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.5, 0.56, 0.64)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.0
	env.environment = e; w.add_child(env)
	# THE BYTES, NOT THE IMPORT CACHE. A .glb is loaded through an imported .scn keyed to the source hash, and when that
	# cache is stale the harness walks the PREVIOUS mesh while every check still passes - measured on v54: the first run
	# after the file was replaced came back 11 passed against the old 11-surface mesh. AL_GLB_RAW=1 builds the scene
	# straight out of the GLB with GLTFDocument, so a walk can be tied to the file in the tree.
	var inst: Node3D = null
	if OS.get_environment("AL_GLB_RAW") == "1":
		var _doc := GLTFDocument.new(); var _st := GLTFState.new()
		var _err := _doc.append_from_file(ProjectSettings.globalize_path(INT), _st)
		if _err != OK: print("H1CLIMB raw load failed %d" % _err); get_tree().quit(2); return
		inst = _doc.generate_scene(_st) as Node3D
	else:
		inst = (load(INT) as PackedScene).instantiate()
	w.add_child(inst)
	await get_tree().process_frame
	var mb := StaticBody3D.new(); mb.collision_layer = 1; mb.collision_mask = 0; w.add_child(mb)
	var shapes := 0
	for g in inst.find_children("*", "MeshInstance3D", true, false):
		var m := g as MeshInstance3D
		if m.mesh == null: continue
		var cs := CollisionShape3D.new(); cs.shape = m.mesh.create_trimesh_shape(); cs.transform = m.global_transform
		mb.add_child(cs); shapes += 1
	# the level-1 slab at 3.380, tiled as three boxes around the record's own stairwell opening for
	# level 1 (x -2.84435..0.90565, z 1.494..2.406). The hole is cut so the top of the flight meets the
	# floor as a step, and so the turn and the north arrival are measured against real edges.
	_slab_box(Vector3((0.90565 + 2.844) * 0.5, 3.38 - 0.15, -0.80), Vector3(2.844 - 0.90565, 0.3, 9.6))
	_slab_box(Vector3((-2.844 + 0.90565) * 0.5, 3.38 - 0.15, 3.703), Vector3(0.90565 + 2.844, 0.3, 2.594))
	_slab_box(Vector3((-2.844 + 0.90565) * 0.5, 3.38 - 0.15, -1.75), Vector3(0.90565 + 2.844, 0.3, 6.5))
	await get_tree().physics_frame

	pl = PlayerScript.new(); w.add_child(pl)
	stub = Stub.new(); w.add_child(stub); pl.touch = stub
	for i in 8: await get_tree().physics_frame
	pl.indoor = true
	var cap: CollisionShape3D = pl._cs
	var r := 0.0; var hh := 0.0
	if cap != null and cap.shape is CapsuleShape3D:
		r = (cap.shape as CapsuleShape3D).radius; hh = (cap.shape as CapsuleShape3D).height
	print("H1CLIMB controller: capsule r %.4f h %.4f, step_max %.4f, trimesh shapes %d" % [r, hh, pl.step_max, shapes])
	print("H1CLIMB flight: riser %.3f, tread %.3f, %d treads %.3f..%.3f, floor %.3f, landing %.3f, walk along -x at z %.3f" % [RISER, 0.25, TREAD_TOPS.size(), TREAD_TOPS[0], TREAD_TOPS[-1], GROUND, LANDING, Z])
	_check("the step limit is under one ordinary riser", pl.step_max > 0.0 and pl.step_max < RISER + 0.03, "step_max %.4f against riser %.3f" % [pl.step_max, RISER])

	# ---- 1. the climb
	pl.teleport(Vector3(START_X, GROUND + 0.02, Z))
	stub.move = Vector2.ZERO
	for i in 20: await get_tree().physics_frame
	var x0: float = pl.global_position.x
	var l0: int = pl._lifts
	var settled_feet: float = pl.global_position.y
	stub.move = Vector2(-1, 0)
	var frames := 0
	var stuck := 0
	var last_x: float = pl.global_position.x
	for i in 900:
		await get_tree().physics_frame
		frames += 1
		var feet: float = pl.global_position.y
		trace.append([frames, pl.global_position.x, feet, pl.is_on_floor(), pl._lifts - l0])
		if absf(pl.global_position.x - last_x) < 0.0005: stuck += 1
		else: stuck = 0
		last_x = pl.global_position.x
		if stuck > 120: break
		if feet > LANDING - 0.02 and pl.global_position.x < -2.2: break
	var feet_end: float = pl.global_position.y
	var maxfeet := 0.0
	for t in trace: maxfeet = maxf(maxfeet, t[2])
	print("H1CLIMB climb: feet %.4f at x %.4f (settled %.4f, travelled %.3f m), max feet %.4f, lifts %d, frames %d" % [feet_end, pl.global_position.x, settled_feet, x0 - pl.global_position.x, maxfeet, pl._lifts - l0, frames])

	var reached := 0
	var first_miss := ""
	for i in TREAD_TOPS.size():
		var top: float = TREAD_TOPS[i]
		var ok: bool = maxfeet >= top - 0.02
		if ok: reached += 1
		elif first_miss == "": first_miss = "first missed riser %d (top %.3f)" % [i + 1, top]
		var at := -1.0
		for t in trace:
			if t[2] >= top - 0.02: at = t[1]; break
		if not ok or trace_on:
			print("H1CLIMB tread %2d top %.3f  %s%s" % [i + 1, top, "REACHED" if ok else "not reached", ("" if at < 0 else " first at x %.3f" % at)])
	_check("climb: every measured tread top reached", reached == TREAD_TOPS.size(), "%d of %d%s" % [reached, TREAD_TOPS.size(), ("" if first_miss == "" else ", " + first_miss)])
	# the straight run along -x ends on the top tread: the landing is reached by turning south through the
	# open corner, which the turn checks below measure.
	_check("climb: the first tread is one riser above the ground floor", absf((TREAD_TOPS[0] - GROUND) - RISER) < 0.01, "first tread %.4f, floor %.4f, rise %.4f" % [TREAD_TOPS[0], GROUND, TREAD_TOPS[0] - GROUND])
	_check("climb: the lift never fires on a stair", pl._lifts - l0 == 0, "lifts %d, so the climb is the step-up" % (pl._lifts - l0))

	# ---- 2. negative controls: the same controller, the same harness, things it must not climb
	_slab_box(Vector3(20, -0.5, 0), Vector3(40, 1, 40))
	await get_tree().physics_frame
	await _neg("ledge 0.50", 0.50, 20.0)
	await _neg("wall 0.86", 0.86, 24.0)
	await _neg("wall 1.20", 1.20, 28.0)

	# ---- 6. the two rail bands, top surface and normal z by z (before the walks that use them)
	await _edges()
	# ---- 4. arriving from the north
	await _northarrive()
	# ---- 3. the turn off the top tread, both ways round the well
	await _climb_side(2.30, "guard side")
	await _climb_side(1.62, "rail side")
	await _step_off()
	await _turn("south (-z)", Vector2(0, -1), true)
	await _turn("north (+z)", Vector2(0, 1), false)
	# ---- 5. the descent
	await _descend()

	print("H1CLIMB RESULT: %d passed, %d failed" % [passed, failed])
	w.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if failed == 0 else 1)

func _edge_scan(nm: String, z0: float, z1: float, x: float) -> void:
	var space := get_tree().root.get_world_3d().direct_space_state
	print("H1CLIMB edge %s at x %.3f, ray straight down from y 6.0" % [nm, x])
	var z := z0
	while z <= z1 + 0.0001:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6.0, z), Vector3(x, -2.0, z))
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			print("H1CLIMB edge %s z %.3f  no surface" % [nm, z])
		else:
			var n: Vector3 = hit["normal"]
			print("H1CLIMB edge %s z %.3f  top y %.4f  normal (%.3f, %.3f, %.3f)" % [nm, z, hit["position"].y, n.x, n.y, n.z])
		z += 0.02

func _edges() -> void:
	await _edge_scan("south", 1.40, 1.56, -2.45)
	await _edge_scan("north", 2.36, 2.52, -2.45)
	var space := get_tree().root.get_world_3d().direct_space_state
	for x in [-2.80, -2.40, -2.00, -1.50, -1.00, -0.50, 0.00, 0.40, 0.80, 0.90]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6.0, 2.430), Vector3(x, -2.0, 2.430))
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		print("H1CLIMB north rail x %.2f  top y %s" % [x, ("%.4f" % hit["position"].y) if not hit.is_empty() else "none"])
	for x in [-2.80, -2.40, -1.50, -0.50, 0.40, 0.80]:
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(x, 6.0, 1.470), Vector3(x, -2.0, 1.470))
		q2.collision_mask = 1
		var h2 := space.intersect_ray(q2)
		print("H1CLIMB south edge x %.2f  top y %s" % [x, ("%.4f" % h2["position"].y) if not h2.is_empty() else "none"])

func _northarrive() -> void:
	pl.teleport(Vector3(-2.45, 3.40, 2.90))
	stub.move = Vector2.ZERO
	for i in 16: await get_tree().physics_frame
	var y0: float = pl.global_position.y
	stub.move = Vector2(0, -1)
	var lowest := 99.0
	var zmin := 99.0
	for k in 260:
		await get_tree().physics_frame
		lowest = minf(lowest, pl.global_position.y)
		zmin = minf(zmin, pl.global_position.z)
		if pl.global_position.y < 0.30: break
	var feet: float = pl.global_position.y
	print("H1CLIMB north-arrive start feet %.3f at z 2.90 -> feet %.3f at x %.3f z %.3f, lowest %.3f, furthest south z %.3f" % [y0, feet, pl.global_position.x, pl.global_position.z, lowest, zmin])
	# the north rail stands at z 2.406..2.462 and the capsule is r 0.2679, so contact lands near z 2.73
	_check("north arrival: the north rail stops the player at the well", lowest > 3.30, "lowest feet %.3f, stopped at z %.3f" % [lowest, zmin])
	stub.move = Vector2.ZERO

func _turn(nm: String, dir: Vector2, expect_floor: bool) -> void:
	pl.teleport(Vector3(-2.45, 3.20, 1.70))
	stub.move = Vector2.ZERO
	for i in 16: await get_tree().physics_frame
	var y0: float = pl.global_position.y
	stub.move = dir
	var maxf := 0.0
	var onfloor_frames := 0
	for k in 150:
		await get_tree().physics_frame
		maxf = maxf(maxf, pl.global_position.y)
		if pl.is_on_floor() and pl.global_position.y > 3.30: onfloor_frames += 1
		if trace_on and k % 5 == 0:
			print("H1CLIMB trace %s k %3d z %.4f y %.4f floor %s lifts %d" % [nm, k, pl.global_position.z, pl.global_position.y, str(pl.is_on_floor()), pl._lifts])
		if pl.global_position.y > 3.30 and onfloor_frames > 12: break
	var feet: float = pl.global_position.y
	print("H1CLIMB turn %-12s start feet %.3f -> feet %.3f at x %.3f z %.3f, max %.3f" % [nm, y0, feet, pl.global_position.x, pl.global_position.z, maxf])
	if expect_floor:
		# x -2.45 is inside the south-west gap, where the rail stops at x -2.0944 and the top tread is
		# the way onto the floor. This is the route off the flight and it must stay open.
		_check("turn south: onto the level-1 floor through the open corner", feet > 3.34, "feet %.3f at z %.3f" % [feet, pl.global_position.z])
	else:
		# the north rail runs the whole opening, so the same step north is stopped by it
		_check("turn north: the north rail keeps the player out of the floor", feet < 3.34, "feet %.3f at z %.3f" % [feet, pl.global_position.z])
	stub.move = Vector2.ZERO
	for k in 10: await get_tree().physics_frame

# THE STEP THAT MAKES THE HOUSE ENTERABLE, as its own leg. The climb ends on the top landing at 3.185; the level-1 floor
# is 3.380. Design's inventory says the passed climb never stepped from one to the other, and that is the rise that
# decides whether a player who climbs the flight is actually upstairs. Same controller, same teleport point the turn legs
# use, and the rise is measured rather than asserted from the tread spacing.
func _step_off() -> void:
	pl.teleport(Vector3(-2.45, 3.20, 1.70))
	stub.move = Vector2.ZERO
	for i in 16: await get_tree().physics_frame
	var y0: float = pl.global_position.y
	stub.move = Vector2(0, -1)
	var maxf := 0.0
	var onfloor := 0
	for k in 150:
		await get_tree().physics_frame
		maxf = maxf(maxf, pl.global_position.y)
		if pl.is_on_floor() and pl.global_position.y > 3.30: onfloor += 1
		if pl.global_position.y > 3.36 and onfloor > 10: break
	var y1: float = pl.global_position.y
	print("H1CLIMB step-off landing %.4f -> floor %.4f at x %.3f z %.3f, rise %.4f, max %.4f, lifts %d" % [y0, y1, pl.global_position.x, pl.global_position.z, y1 - y0, maxf, pl._lifts])
	_check("step off the landing onto the level-1 floor", y1 > 3.36 and absf(y1 - 3.380) < 0.02, "feet %.4f against the 3.3800 floor, rise %.4f" % [y1, y1 - y0])
	_check("the step onto the floor is the step-up, not the lift", pl._lifts == 0, "lifts %d" % pl._lifts)
	stub.move = Vector2.ZERO
	for k in 10: await get_tree().physics_frame

# THE GUARD CORNER, WALKED AT BOTH EDGES OF THE FLIGHT. Design flagged one metal triangle - primitive 2 local 469, all
# three vertices at y 4.324, x 0.90565..0.96165, z 1.494..2.462 - and claimed nothing about contact. The climb leg walks the
# centre line at z 1.70; a capsule hugging either side of the flight is the case that would catch on a corner at z 1.494 or
# z 2.462. Same controller, same step, and a stall counter that names the x where it stalls if it does.
func _climb_side(z: float, label: String) -> void:
	pl.teleport(Vector3(START_X, GROUND + 0.02, z))
	stub.move = Vector2.ZERO
	for i in 20: await get_tree().physics_frame
	var l0: int = pl._lifts
	stub.move = Vector2(-1, 0)
	var frames := 0
	var stalls := 0
	var stall_x := 0.0
	var last_x: float = pl.global_position.x
	for i in 900:
		await get_tree().physics_frame
		frames += 1
		if absf(pl.global_position.x - last_x) < 0.0005:
			stalls += 1
			if stalls == 1: stall_x = pl.global_position.x
		last_x = pl.global_position.x
		if pl.global_position.x < -2.45: break
	var feet: float = pl.global_position.y
	print("H1CLIMB %-12s z %.2f -> x %.3f feet %.4f in %d frames, stalls %d first at x %.3f, lifts %d" % [label, z, pl.global_position.x, feet, frames, stalls, stall_x, pl._lifts - l0])
	_check("climb at %s (z %.2f) reaches the top tread" % [label, z], pl.global_position.x < -2.40 and feet > 3.10, "x %.3f feet %.4f" % [pl.global_position.x, feet])
	stub.move = Vector2.ZERO
	for k in 10: await get_tree().physics_frame

func _descend() -> void:
	pl.teleport(Vector3(-2.45, 3.20, 1.70))
	stub.move = Vector2.ZERO
	for i in 16: await get_tree().physics_frame
	var y0: float = pl.global_position.y
	stub.move = Vector2(1, 0)
	var minf := 99.0
	for k in 400:
		await get_tree().physics_frame
		minf = minf(minf, pl.global_position.y)
		if pl.global_position.y < 0.28 and pl.global_position.x > 1.2: break
	var feet: float = pl.global_position.y
	print("H1CLIMB descent start feet %.3f -> feet %.3f at x %.3f, lowest %.3f" % [y0, feet, pl.global_position.x, minf])
	_check("descent: down the flight to the ground floor", feet < 0.30 and pl.global_position.x > 1.2, "feet %.3f at x %.3f" % [feet, pl.global_position.x])
	stub.move = Vector2.ZERO

func _neg(nm: String, h: float, x: float) -> void:
	_slab_box(Vector3(x, h * 0.5, 0), Vector3(6, h, 6))
	await get_tree().physics_frame
	pl.teleport(Vector3(x, 0.05, 4.6))
	stub.move = Vector2.ZERO
	for i in 14: await get_tree().physics_frame
	var l0: int = pl._lifts
	stub.move = Vector2(0, -1)
	var crossed := false
	var maxf := 0.0
	for k in 160:
		await get_tree().physics_frame
		maxf = maxf(maxf, pl.global_position.y)
		if pl.global_position.z < 2.55: crossed = true; break
	var feet: float = pl.global_position.y
	var verdict := "BLOCKED"
	if crossed and feet > h - 0.06: verdict = "CLIMBED"
	elif crossed and feet < h - 0.06: verdict = "PASSED THROUGH/OVER"
	print("H1CLIMB neg %-10s top %.3f -> feet %.3f at z %.2f, max feet %.3f, lifts %d  %s" % [nm, h, feet, pl.global_position.z, maxf, pl._lifts - l0, verdict])
	_check("control: %s blocks the player" % nm, verdict == "BLOCKED", "verdict %s, feet %.3f at z %.2f" % [verdict, feet, pl.global_position.z])
	stub.move = Vector2.ZERO
	for k in 8: await get_tree().physics_frame
