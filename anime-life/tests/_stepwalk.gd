# WALK THE STEP-LIKE FACES IN H3 AND H6, the same columns as H5. Neither house has a flight in its record, so the two
# steps are read from the meshes: H6 has a tread at y 1.080 and one at 1.320 at the same centre, H3 has 0.930 and 1.230.
# The point of the run is not to make them climb: it is to say whether a body takes a step there at all, with arms,
# lifts, ticks and final y, so "flush treads fail" can be tested as a class rather than assumed from one house.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_stepwalk.gd
extends SceneTree
func _walk(m, room: String, at: Vector3, dir: Vector3, rise_note: String) -> void:
	m.enter(room, Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	if m.interior == null:
		print("STEPW %s interior never built" % room); return
	var p = m.player
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	p.teleport(org + at)
	p.yaw = atan2(-dir.x, -dir.z)
	for i: int in 25: await physics_frame
	var g0: Vector3 = iv.to_local(p.global_position)
	var l0: int = p._lifts; var a0: int = p._climb_arms; var t0: int = p._climb_ticks
	Input.action_press("ui_up")
	for i: int in 90: await physics_frame
	Input.action_release("ui_up")
	var g1: Vector3 = iv.to_local(p.global_position)
	print("STEPW %s %s: settled (%.4f,%.4f,%.4f) -> (%.4f,%.4f,%.4f) arms %d lifts %d ticks %d reason '%s' %s" % [room, rise_note, g0.x, g0.y, g0.z, g1.x, g1.y, g1.z, int(p._climb_arms) - a0, int(p._lifts) - l0, int(p._climb_ticks) - t0, str(p._dest_reason), "STEPPED" if g1.y > g0.y + 0.05 else "NOT STEPPED"])
	m.exit_interior()
	for i: int in 20: await process_frame
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	# H6: tread centre (1.2500, 1.1750); approach from +z walking -z, rise 1.080 -> 1.320 = 0.2400
	await _walk(m, "et_house_6_int", Vector3(1.25, 1.13, 1.75), Vector3(0, 0, -1), "rise 0.2400 (1.080->1.320)")
	# H3: tread centre (-1.2500, -1.1500); rise 0.930 -> 1.230 = 0.3000
	await _walk(m, "et_house_3_int", Vector3(-1.25, 0.98, -1.75), Vector3(0, 0, 1), "rise 0.3000 (0.930->1.230)")
	quit(0)
