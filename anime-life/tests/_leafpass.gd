# THE DOORWAY IS PASSABLE WHEN THE LEAF IS OPEN AND BLOCKED WHEN IT IS SHUT.
#
# WHY THIS TEST EXISTS. world/interior.gd's raw build calls create_trimesh_collision() on every MeshInstance3D in the
# interior, and that includes the moving leaf (leaf_front). Reading that line, it looks as if the leaf gets a collider
# baked at the rest pose in the room's space and never moved, so an open door would still collide shut. It does not:
# IN GODOT 4.3 create_trimesh_collision() ADDS THE StaticBody3D AS A CHILD OF THE MESH NODE, so the body sits under
# leaf_front and inherits every rotation _leaf_set writes. That is the whole reason the door works, it is not stated
# anywhere in the code, and a future change to that loop - excluding the leaf, building the body somewhere else,
# reordering _bind_leaf - could break it silently. So the behaviour design asked for is pinned here:
#   closed leaf blocks the player, open leaf lets him through.
#
# SCOPE, so nobody assumes more than this covers: a node scan of the six interiors in assets/models/easttown/interiors
# finds exactly ONE door-leaf node in the whole set - leaf_front in et_house_4_int. H1, H2, H3, H5 and H6 have no leaf
# node at all, so this test says nothing about them.
#
# TWO INSTRUMENTS, because they answer different questions: three rays straight through the leaf plane at three heights
# (the mechanism, deterministic) and a real walk with the room's own player driven by the same stub input the other walk
# harnesses use (the thing design asked to see). The leaf's own tick is switched off for both, so the pose is the one
# this harness sets and nothing else moves it.
#
# VALIDATED AGAINST AN UNCHANGED TREE: run on a clean worktree at origin/main 78119fa it prints the same numbers as on
# any branch that only adds this file - closed 3/3 rays and a walk stopping 0.2679 m short of the leaf face (the capsule
# radius), open 0/3 rays and a walk 0.96 m past the door plane. A control that had failed there would have meant the
# test was measuring something other than the door.
#
#   /tmp/Godot_v4.3-stable_linux.x86_64 --headless --path . -s tests/_leafpass.gd
extends SceneTree
const DOOR_Z := -2.1780        # the leaf hinge plane; the leaf hangs at z -2.2530..-2.2080
const CAPSULE_R := 0.2679      # the player's own radius, so a closed leaf stops him this far from its face
const LEAF_COL_NAME := "leaf_front_col"   # what Godot names the body create_trimesh_collision() adds
class Stub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	# world/main.gd writes these every frame when a touch surface is present (it only sets visible/text on them), so
	# plain Buttons keep the log clean without building a UI. The list is every t.* member main.gd touches.
	var sitbtn := Button.new()
	var slpbtn := Button.new()
	var vbtn := Button.new()
	var cbtn := Button.new()
	var dncbtn := Button.new()
	var qbtn := Button.new()
	var obtn2 := Button.new()
	var hint := Label.new()
	var dir := Vector2.ZERO
	var span := 0.0
	var extra := 0.0
	var drv := 0.0
	var phone_host := false
	var _open := false
	# main.gd CALLS these three on the touch surface
	func hide_open() -> void: _open = false
	func show_open() -> void: _open = true
	func take_open() -> bool: return _open
	var cam_pressed := false
	var dance_pressed := false
	var quality_pressed := false
	var view_pressed := false
	var sit_pressed := false
	var sleep_pressed := false
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false
var m
var it
var stub: Stub
var frames := 0
var fails := 0
func _process(_d: float) -> bool:
	frames += 1
	if frames > 60000: print("WATCHDOG"); quit(9)
	return false
func check(ok: bool, what: String) -> void:
	print("LEAFDOOR %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok: fails += 1
func _initialize() -> void:
	Engine.max_physics_steps_per_frame = 1
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 40: await physics_frame
	var ff
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	if ff == null: print("LEAFDOOR FAIL no far field, nothing to build"); quit(2); return
	ff._et_interior(3)
	var spec: Dictionary = ff.et_specs()["et_house_4_int"]
	it = load("res://world/interior.gd").new()
	it.position = Vector3(0, 0, 1400)
	root.add_child(it)
	if not it.build("et_house_4_int", spec, {}):
		print("LEAFDOOR FAIL the room did not build"); quit(3); return
	for i: int in 8: await physics_frame
	if it._leaf == null: print("LEAFDOOR FAIL no leaf bound, the test would pass for the wrong reason"); quit(4); return
	it.set_process(false); it.set_physics_process(false)
	# THE MECHANISM ITSELF: the body the generic loop made has to be a child of the leaf, or it cannot follow the swing.
	var col: Node = it._leaf.get_node_or_null(LEAF_COL_NAME)
	check(col != null, "the leaf's collider %s is a CHILD of leaf_front (that is what makes it follow the swing)" % LEAF_COL_NAME)
	var hinge: Vector3 = it.LEAF_HINGE
	var leaf_mid := Vector3(hinge.x + 0.45, 1.20, -2.2300)
	var space: PhysicsDirectSpaceState3D = it.get_world_3d().direct_space_state
	var rays := {}
	for frac in [0.0, 1.0]:
		it._leaf_set(frac)
		await physics_frame
		await physics_frame
		var hits := 0
		for dy in [-0.6, 0.0, 0.6]:
			var q := PhysicsRayQueryParameters3D.create(leaf_mid + Vector3(0, dy, -1.2) + it.position, leaf_mid + Vector3(0, dy, 1.2) + it.position)
			if not space.intersect_ray(q).is_empty(): hits += 1
		rays[frac] = hits
	check(int(rays[0.0]) == 3, "closed leaf: 3 of 3 rays through the leaf plane hit it (got %d)" % int(rays[0.0]))
	check(int(rays[1.0]) == 0, "open leaf: 0 of 3 rays through the leaf plane hit it (got %d)" % int(rays[1.0]))
	# THE WALK design asked to see: outside the door, driven straight at it for 150 physics frames.
	var pl = m.player
	stub = Stub.new(); root.add_child(stub); pl.touch = stub
	var walked := {}
	for frac in [1.0, 0.0]:
		it._leaf_set(frac)
		pl.global_position = it.position + Vector3(hinge.x + 0.45, 0.30, -3.60)
		pl.velocity = Vector3.ZERO
		stub.move = Vector2(0, 1)
		var best: float = pl.global_position.z
		for i: int in 150:
			await physics_frame
			it._leaf_set(frac)
			best = maxf(best, pl.global_position.z)
		stub.move = Vector2.ZERO
		walked[frac] = best - it.position.z
		print("LEAFDOOR walk open_frac %.1f : furthest z %.4f (door plane %.4f)" % [frac, walked[frac], DOOR_Z])
	check(float(walked[1.0]) > DOOR_Z + 0.50, "open leaf: the player walks THROUGH the doorway (reached z %.4f, needs past %.4f)" % [float(walked[1.0]), DOOR_Z + 0.50])
	check(float(walked[0.0]) < DOOR_Z - 0.15, "closed leaf: the player is STOPPED short of it (reached z %.4f, needs before %.4f)" % [float(walked[0.0]), DOOR_Z - 0.15])
	print("LEAFDOOR RESULT: %s" % ("PASS, the doorway behaves as design asked" if fails == 0 else "%d FAILED" % fails))
	quit(0 if fails == 0 else 1)
