extends SceneTree
# PASSAGES AT AN ANGLE. A door that passes straight and jams at 30 degrees is a door the player fights every time they
# come home. Each run: axis, angle, start, end, and whether it crossed the opening.
var m: Node
var pl: CharacterBody3D
var org: Vector3

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 45: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 40: await physics_frame
	pl = m.player
	org = m.interior.global_position

	# FRONT DOOR: passage 0.8399, centre x 1.5427, wall inner z -2.2668 outer -2.4137
	for ang in [0.0, -30.0, 40.0, -40.0]:
		await _run("door %+3.0f" % ang, Vector3(1.5427, 0.30, -1.40), sin(deg_to_rad(ang)), -cos(deg_to_rad(ang)), 150, "z<-2.60")
	# STAIR: clear width 0.8291, centre x 2.365, foot z -1.63 climbing to -5.45

	print("SLIDE max_slides/safe_margin run complete")
	quit()

func _run(nm: String, start: Vector3, dx: float, dz: float, frames: int, test: String):
	pl.teleport(org + start)
	pl.yaw = atan2(-dx, -dz)
	for i in 12: await physics_frame
	var p0: Vector3 = pl.global_position
	Input.action_press("ui_up")
	var best := 1e9
	for i in frames:
		await physics_frame
		var p: Vector3 = pl.global_position
		if dz < 0.0: best = minf(best, p.z - org.z)
		else: best = minf(best, -(p.z - org.z))
	Input.action_release("ui_up")
	for i in 4: await physics_frame
	var p1: Vector3 = pl.global_position
	var ok := false
	if test == "z>3.40": ok = (p1.z - org.z) > 3.40
	elif test == "z<-2.60": ok = (p1.z - org.z) < -2.60
	else: ok = (p1.y - org.y) > 1.0
	print("PASS %-14s start=(%.2f,%.2f) end=(%.2f,%.2f) y=%.2f travelled=%.2fm crossed=%s" % [
		nm, p0.x - org.x, p0.z - org.z, p1.x - org.x, p1.z - org.z, p1.y - org.y,
		Vector2(p1.x - p0.x, p1.z - p0.z).length(), str(ok)])
