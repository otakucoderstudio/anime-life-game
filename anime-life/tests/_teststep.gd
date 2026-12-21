# THE VARIABLE THAT H2 AND H5 DIFFER BY, IN ONE ROOM, ON ONE CONTROLLER. Two steps built in open ground away from any
# house: both 0.1950 rise over a 0.3000 tread, one with the riser flush with the tread's front edge (H5's shape) and one
# with the tread overhanging it by 0.0300 (H2's shape). The ramp case is not built here because H1 already is it: a body
# walks H1's 35 degree ramp to the top with zero lifts, measured today in tests/_climbctl.gd.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_teststep.gd
extends SceneTree
const Y0 := 200.0   # in the air, where nothing else in the world can be under or beside the test
func _slab(at: Vector3, size: Vector3, rot_x := 0.0) -> StaticBody3D:
	at = at + Vector3(0, Y0, 0)
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new(); sh.size = size
	cs.shape = sh
	b.add_child(cs)
	root.add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.RIGHT, rot_x), at)
	return b
func _case(m, x: float, nosed: bool, label: String) -> void:
	var p = m.player
	# ground at y 0 from z 58 to z 64
	_slab(Vector3(x, -0.5, 61.0), Vector3(3.0, 1.0, 6.0))
	# the step: top at 0.195, front face at z 60.0, body of the step behind it (z 59.7..60.0)
	_slab(Vector3(x, 0.0975, 59.85), Vector3(3.0, 0.195, 0.30))
	if nosed:
		# a 0.0300 overhang: a 0.0400 thick lip whose top is the tread, reaching z 60.03 with air under it
		_slab(Vector3(x, 0.175, 60.015), Vector3(3.0, 0.040, 0.030))
	for i: int in 6: await physics_frame
	p.teleport(Vector3(x, Y0 + 0.10, 61.4))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	var y0: float = p.global_position.y
	var l0: int = p._lifts; var a0: int = p._climb_arms; var t0: int = p._climb_ticks
	Input.action_press("ui_up")
	for i: int in 90: await physics_frame
	Input.action_release("ui_up")
	var g: Vector3 = p.global_position
	print("TSTEP %-6s: y %.4f -> %.4f (above Y0) at z %.4f, arms %d lifts %d ticks %d reason '%s' %s" % [label, y0, g.y, g.z, int(p._climb_arms) - a0, int(p._lifts) - l0, int(p._climb_ticks) - t0, str(p._dest_reason), "STEPPED" if g.y > y0 + 0.05 else "NOT STEPPED"])
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	await _case(m, 60.0, false, "flush")
	await _case(m, 66.0, true, "nosed")
	quit(0)
