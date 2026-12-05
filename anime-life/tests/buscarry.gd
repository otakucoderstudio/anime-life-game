extends SceneTree
# A passenger standing in the aisle must stay where he stands while the bus moves: a friend driving moves the bus
# through the network path, and the body used to be left behind in world space and fall out of the bus.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(10)
	p = m.player; var b = m.bus; var fails := 0
	var dw: Vector3 = b.door_world(1)
	p.teleport(Vector3(dw.x, 0.45, dw.z + 1.2)); await _w(40)
	p.touch._open = true
	await _w(150)
	var inside0: bool = b.state == "in"
	print("BC boarded state=", b.state, " ", "PASS" if inside0 else "FAIL"); if not inside0: fails += 1
	p.teleport(b.to_global(Vector3(0.0, 1.05, 0.5)))
	await _w(20)
	var lp0: Vector3 = b.to_local(p.global_position)
	for i in 150:
		var fwd: Vector3 = -b.global_transform.basis.z
		b.global_position += fwd * 0.14
		if i % 30 == 0: b.rotation.y += 0.05
		await physics_frame
	var lp1: Vector3 = b.to_local(p.global_position)
	var drift: float = Vector2(lp1.x - lp0.x, lp1.z - lp0.z).length()
	var in_now: bool = b.state == "in" and absf(lp1.x) < 1.2 and absf(lp1.z) < 5.5 and absf(lp1.y - lp0.y) < 0.4
	# walking inside the moving bus must still work: the carry adds the bus's motion, it does not freeze the walker
	var lpz0: float = b.to_local(p.global_position).z
	Input.action_press("ui_up")
	for i in 30: await physics_frame
	Input.action_release("ui_up")
	var lpz1: float = b.to_local(p.global_position).z
	var walked: bool = absf(lpz1 - lpz0) > 0.4
	print("BC walk inside moving bus dz %.2f  %s" % [lpz1 - lpz0, "PASS" if walked else "FAIL"])
	if not walked: fails += 1
	for i in 20: await physics_frame
	print("BC drift %.3f m  local=%.2f,%.2f,%.2f  state=%s  still_in=%s  %s" % [drift, lp1.x, lp1.y, lp1.z, b.state, str(in_now), "PASS" if (drift < 0.35 and in_now) else "FAIL"])
	if drift >= 0.35 or not in_now: fails += 1
	print("BC ", "PASS" if fails == 0 else "FAIL")
	quit()
