# A CLIMB THAT STALLS AT SOMETHING THAT IS NOT ITS DESTINATION. The candidate control for the arrival conjunction: a
# legal 0.195 step with a slab 0.10 above its tread top, so the body can arm the climb, rise, and then be stopped by its
# head rather than by the step. Every frame prints whether the climb is active, the floor contact's height, the height it
# is climbing to, and whether the body moved - so it says whether "contact at the destination height and dy == 0" can be
# reached by a stall that is not an arrival.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_ceilstep.gd
extends SceneTree
func _enter(m, room: String) -> bool:
	m.enter(room, Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	return m.interior != null
func _box(parent: Node, at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new(); sh.size = size
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	b.global_position = at
	return b
func _floor_contact_y(p) -> float:
	if not p.is_on_floor(): return NAN
	var fn: Vector3 = p.get_floor_normal()
	for i in p.get_slide_collision_count():
		var c: KinematicCollision3D = p.get_slide_collision(i)
		if c.get_normal().dot(fn) > 0.99: return c.get_position().y
	return NAN
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	if not await _enter(m, "et_house_5_int"):
		print("CEIL H5 interior never built"); quit(1); return
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	# the same clear spot the clean wall control found
	var spot: Vector3 = org + Vector3(-2.2, 0.26, -0.6)
	var step_top: float = 0.26 + 0.195
	_box(m, org + Vector3(-2.2, 0.26 + 0.0975, -1.6), Vector3(1.6, 0.195, 0.60))
	# the slab: its underside 0.10 above the step's tread top, over the step and the approach
	_box(m, org + Vector3(-2.2, step_top + 0.10 + 0.10, -1.60), Vector3(1.6, 0.20, 1.20))
	for i: int in 6: await physics_frame
	p.teleport(spot + Vector3(0, 0.06, 0))
	p.yaw = 0.0
	for i: int in 25: await physics_frame
	print("CEIL placed body y %.4f floor %s, step top %.4f, slab underside %.4f (%.4f above the tread)" % [
		p.global_position.y - org.y, str(p.is_on_floor()), step_top, step_top + 0.10, 0.10])
	var prev_y: float = p.global_position.y
	var stalls := 0
	var conj := 0
	Input.action_press("ui_up")
	for k: int in 80:
		await physics_frame
		var y: float = p.global_position.y
		var dy: float = y - prev_y
		prev_y = y
		if p._climbing:
			var target: float = float(p._climb_y0) + float(p._climb_rise)
			var cy: float = _floor_contact_y(p)
			if absf(dy) < 0.0001: stalls += 1
			if not is_nan(cy) and cy >= target and absf(dy) < 0.0001: conj += 1
			print("CEIL f%02d y %.4f dy %+.4f ticks %d contact %s target %.4f %s" % [
				k, y - org.y, dy, int(p._climb_ticks),
				("%.4f" % cy) if not is_nan(cy) else "none", target,
				"CONJUNCTION" if (not is_nan(cy) and cy >= target and absf(dy) < 0.0001) else ""])
	Input.action_release("ui_up")
	print("CEIL END y %.4f, stalled frames while climbing %d, frames where the conjunction holds %d" % [
		p.global_position.y - org.y, stalls, conj])
	quit(0)
