extends SceneTree
# DOES A CHARACTER PASS A NARROW ALLEY, MEASURED. Two parallel walls at a chosen gap, the real player scene script and the
# real capsule (radius 0.3/1.12 = 0.2679 m, so 0.536 m across), walked straight through under the normal controller.
# Prints the gap, the capsule across, whether he reached the far end, and his closest approach to each wall.

class TouchStub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false

func _initialize():
	var K := 1.0 / 1.12
	print("ALLEY capsule radius %.4f m, across %.4f m, height %.4f m" % [0.3 * K, 0.6 * K, 1.7 * K])
	for gap in [0.50, 0.60, 0.70, 0.80, 0.86, 1.00]:
		await _run(gap, 0.0, 0.0)
	# off the centre line and pressing into a wall: the case that actually decides a narrow alley
	for gap in [0.60, 0.86]:
		await _run(gap, 0.15, 0.0)
		await _run(gap, 0.0, -0.8)
	quit()

func _run(gap: float, offx: float, pushx: float) -> void:
	var w := Node3D.new(); root.add_child(w)
	var floor := StaticBody3D.new(); var fs := CollisionShape3D.new(); var fb := BoxShape3D.new()
	fb.size = Vector3(30, 0.4, 30); fs.shape = fb; floor.add_child(fs); floor.position = Vector3(0, -0.2, 0)
	w.add_child(floor)
	for s in [-1, 1]:
		var wall := StaticBody3D.new(); var ws := CollisionShape3D.new(); var wb := BoxShape3D.new()
		wb.size = Vector3(0.2, 3.0, 10.0); ws.shape = wb; wall.add_child(ws)
		wall.position = Vector3(s * (gap * 0.5 + 0.1), 1.5, 0)
		w.add_child(wall)
	var pl = load("res://player/player.gd").new()
	var stub := TouchStub.new()
	w.add_child(pl); pl.touch = stub
	pl.global_position = Vector3(offx, 0.1, 3.6)
	for i in 10: await physics_frame
	var t := 0.0
	var minl := 99.0; var minr := 99.0
	while t < 6.0:
		pl._h = Vector2(pushx, -2.6)
		await physics_frame
		t += 1.0 / 60.0
		minl = minf(minl, absf(pl.global_position.x - gap * 0.5))
		minr = minf(minr, absf(pl.global_position.x + gap * 0.5))
		if pl.global_position.z < -4.6: break
	pl._h = Vector2.ZERO
	var passed: bool = pl.global_position.z < -4.6
	print("ALLEY gap %.2f off %.2f push %.2f  passed=%s  reached z %.2f after %.1f s  closest to each wall %.3f / %.3f m (capsule radius %.3f)" % [
		gap, offx, pushx, str(passed), pl.global_position.z, t, minl, minr, 0.3 / 1.12])
	w.queue_free()
	for i in 3: await physics_frame
