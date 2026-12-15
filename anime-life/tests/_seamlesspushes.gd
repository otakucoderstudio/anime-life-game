# THE FOUR PUSHES WITH THE SEAMLESS TRIGGER OFF, so the doorway is geometry and nothing else.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_seamlesspushes.gd
# Shipping scene (res://world/main.tscn), shipping player, input only. main's own physics is switched off after the world
# is up, which is what "the trigger disabled" means: no distance test, no facing test, no room built. What moves the body
# through or stops it is the district's own collision - the wall, the leaf body, the doorway aperture.
extends SceneTree
# LOT can be overridden for the rollout: LOT=G3 godot ... -s this.gd
var LOT := "G2"
const FRAMES := 200
# Both faces are the LOT'S OWN. The first version used world z taken from G2, which declared G3 and G7 blocked
# after they had walked clean through. "Through" is past the wall by more than its thickness; "blocked" is short of it.
var OUT_FACE := -0.05
var IN_FACE := 0.60

var m
var p
var dr := {}

func _push(tag: String, lateral: float, want: String) -> Dictionary:
	# THE APPROACH IS THE DOOR'S OWN BEARING, offset sideways. Aiming at a point 1 m to the side made the body walk
	# diagonally past the building corner (6.9 m away, measured) and proved nothing about the wall.
	var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var ret := Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
	OUT_FACE = door.z - 0.05
	IN_FACE = door.z + 0.60
	var outward: Vector3 = (ret - door).normalized()
	var tangent := Vector3(-outward.z, 0.0, outward.x)
	var base := ret + tangent * lateral + Vector3(0, 0.1, 0)
	p.teleport(base)
	for i: int in 8: await process_frame
	var aim := door + tangent * lateral
	var d: Vector3 = aim - Vector3(base.x, 0.0, base.z)
	p.yaw = atan2(-d.x, -d.z)
	var li: MeshInstance3D = m.district.leaf_slots[LOT]["node"]
	var body: Node = li.get_child(0)
	print("PUSH %s   leaf node at %s, leaf body at %s" % [tag, str(li.global_position), str((body as Node3D).global_position)])
	Input.action_press("ui_up")
	var zmax := -1e9; var ymax := -1e9
	for i: int in FRAMES:
		await physics_frame
		zmax = maxf(zmax, p.global_position.z); ymax = maxf(ymax, p.global_position.y)
		if i % 25 == 0 and p.get_slide_collision_count() > 0:
			var c0: KinematicCollision3D = p.get_slide_collision(0)
			var col0: Object = c0.get_collider()
			print("PUSH %s   f%03d z %.4f y %.4f hit %s n (%.2f, %.2f, %.2f)" % [tag, i, p.global_position.z, p.global_position.y, String((col0 as Node).get_path()) if col0 is Node else "null", c0.get_normal().x, c0.get_normal().y, c0.get_normal().z])
	Input.action_release("ui_up")
	# the verdict is penetration THROUGH THE WALL PLANE, near the aim: zmax alone is not a test, a body that walks
	# diagonally past the building also raises zmax.
	var near_wall := absf((Vector3(p.global_position.x,0,p.global_position.z) - (door + tangent * lateral)).dot(tangent)) < 0.60
	var got := "through" if (zmax > IN_FACE and near_wall) else ("blocked" if zmax < OUT_FACE else "stalled")
	var ok := (want == "record") or got == want
	var judge := "RECORDED" if want == "record" else ("OK" if ok else "WRONG")
	print("PUSH %s %s: zmax %.4f ymax %.4f final (%.4f, %.4f, %.4f) -> %s (wanted %s) %s" % [tag, ("lateral %+.2f" % lateral), zmax, ymax, p.global_position.x, p.global_position.y, p.global_position.z, got, want, judge])
	var lp: Vector3 = p.global_position - Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	print("PUSH %s   slide_collision_count %d" % [tag, p.get_slide_collision_count()])
	for i in p.get_slide_collision_count():
		var c: KinematicCollision3D = p.get_slide_collision(i)
		var col: Object = c.get_collider()
		var path := "null"
		if col is Node: path = String((col as Node).get_path())
		print("PUSH %s   contact [%d] %s normal (%.3f, %.3f, %.3f) at (%.3f, %.3f, %.3f)" % [tag, i, path, c.get_normal().x, c.get_normal().y, c.get_normal().z, c.get_position().x, c.get_position().y, c.get_position().z])
	return {"ok": ok, "got": got, "zmax": zmax}

func _initialize() -> void:
	var e := OS.get_environment("LOT")
	if e != "": LOT = e
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 45: await process_frame
	for d in m.doors:
		if String(d.get("lot", "")) == LOT: dr = d; break
	if dr.is_empty(): print("PUSH lot %s has no door" % LOT); quit(1); return
	p = m.player
	# TRIGGER OFF. The room is never built; every verdict below is collision, not entry.
	m.set_physics_process(false)
	print("PUSH trigger disabled: main physics off, interior %s, threshold %.4f" % [("built" if m.interior != null else "none"), float(dr.get("threshold", 0.0))])
	m.district.leaf_slide(LOT, true)
	for i: int in 40: await process_frame
	var r1 := await _push("1 open doorway, centre", 0.0, "through")
	var r2 := await _push("2 wall 1.00 m beside the door", 1.0, "blocked")
	m.district.leaf_slide(LOT, false)
	for i: int in 40: await process_frame
	var r3 := await _push("3 shut leaf, centre", 0.0, "blocked")
	m.district.leaf_slide(LOT, true)
	for i: int in 40: await process_frame
	# 0.40 IS RECORDED, NOT ASSERTED. The opening is 0.980 and the capsule 0.536, so the clean lateral band is 0.222;
	# at 0.40 there is 0.178 m of the body inside the jamb, and the outcome there moves with physics rate and with world
	# content. Asserting it either way would assert something that is not a property of the door.
	var r4 := await _push("4 open doorway, 0.40 m off centre", 0.40, "record")
	var all: bool = r1.ok and r2.ok and r3.ok and r4.ok
	print("PUSH %s" % ("PASS all four" if all else "FAIL"))
	quit(0 if all else 2)
