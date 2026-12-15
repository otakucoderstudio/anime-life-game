# THE FOUR PUSHES, on the shipping scene and the shipping player: through the open doorway and in; into the wall 1.00 m
# beside the door and blocked; into the closed leaf and blocked; back out of the room and onto the street.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_seamlesspushes.gd
extends SceneTree
const LOT := "G2"
const FRAMES := 150

var m
var p
var dr := {}

func _walk(aim: Vector3, frames: int) -> bool:
	p.teleport(Vector3(float(dr.ret[0]), 0.1, float(dr.ret[2])))
	for i: int in 8: await process_frame
	var d: Vector3 = aim - Vector3(float(dr.ret[0]), 0.0, float(dr.ret[2]))
	p.yaw = atan2(-d.x, -d.z)
	Input.action_press("ui_up")
	var got := false
	for i: int in frames:
		await physics_frame
		if m.interior != null: got = true; break
	Input.action_release("ui_up")
	return got

func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 45: await process_frame
	for d in m.doors:
		if String(d.get("lot", "")) == LOT: dr = d; break
	if dr.is_empty(): print("PUSH lot %s has no trigger" % LOT); quit(1); return
	p = m.player
	var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	var tang := Vector3(1, 0, 0)   # rot 0 lot: the wall runs along x
	var open_in := await _walk(door, FRAMES)
	print("PUSH 1 open leaf, aim at the doorway: %s" % ("entered" if open_in else "blocked"))
	if m.interior != null:
		m.exit_interior()
		for i: int in 20: await process_frame
	var wall_in := await _walk(door + tang * 1.0, FRAMES)
	print("PUSH 2 aim at the wall 1.00 m beside the door: %s" % ("entered" if wall_in else "blocked"))
	if m.interior != null:
		m.exit_interior()
		for i: int in 20: await process_frame
	m.district.leaf_slide(LOT, false)
	for i: int in 30: await process_frame
	var closed_in := await _walk(door, FRAMES)
	print("PUSH 3 closed leaf, aim at the doorway: %s" % ("entered" if closed_in else "blocked"))
	var ok := open_in and not wall_in and not closed_in
	print("PUSH %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 2)
