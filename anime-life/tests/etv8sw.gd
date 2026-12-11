extends SceneTree
# SW corner test: does a capsule driven at Hotaru's SW corner post from OUTSIDE the well get stopped?
# Independent of the player controller: a CharacterBody3D with the player's exact capsule shape,
# driven at 2.2 m/s at the post and at the south rail end. Reports where it ends up and what is under it.
var m: Node
var org: Vector3
const R := 0.2679
const H := 1.5179
const PX0 := 0.8940
const PX1 := 0.9500
const PZ0 := -1.2560
const PZ1 := -1.1440

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	org = m.interior.global_position
	print("SWORG %.4f %.4f %.4f" % [org.x, org.y, org.z])
	_map()
	await _drive(Vector3(0.55, 0, -1.20), Vector3(1, 0, 0), "west face, driven +X from outside")
	await _drive(Vector3(1.35, 0, -1.20), Vector3(-1, 0, 0), "east face, driven -X from inside the well, floor start")
	await _drive(Vector3(1.60, 0, -0.90), Vector3(-1, 0, 0), "from the landing deck driven -X at the post")
	await _drive(Vector3(0.92, 0, -1.65), Vector3(0, 0, 1), "north face, driven +Z")
	await _drive(Vector3(0.92, 0, -0.75), Vector3(0, 0, -1), "south face, driven -Z, floor start")
	await _drive(Vector3(0.55, 0, -1.10), Vector3(1, 0, 0), "rail end plane x0.95, driven +X at z -1.10")
	await _drive(Vector3(0.55, 0, -1.30), Vector3(1, 0, 0), "rail end plane x0.95, driven +X at z -1.30")
	await _drive(Vector3(0.70, 0, -1.55), Vector3(1, 0, 0.6).normalized(), "diagonal from SW toward the corner")
	await _drive(Vector3(0.92, 0, -1.60), Vector3(0, 0, 1), "rail line, driven +Z through the post box, floor start")
	print("SW done")
	quit()

func _floor(x: float, z: float, top: float) -> Array:
	top = min(top, 4.00)
	var q := PhysicsRayQueryParameters3D.create(org + Vector3(x, top, z), org + Vector3(x, -6, z))
	var h: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty(): return [-99.0, ""]
	return [h.position.y - org.y, str(h.collider.name)]

func _map() -> void:
	var x := 0.30
	while x <= 1.70:
		var z := -1.90
		var row := "SWMAP x %.2f:" % x
		while z <= -0.40:
			var f: Array = _floor(x, z, 4.6)
			row += "  z%.2f=%.3f" % [z, f[0]]
			z += 0.20
		print(row)
		x += 0.20

func _drive(start: Vector3, dir: Vector3, label: String) -> void:
	var f: Array = _floor(start.x, start.z, 4.6)
	var feet := Vector3(start.x, f[0] + 0.02, start.z)
	var b := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new(); sh.radius = R; sh.height = H
	cs.shape = sh; cs.position = Vector3(0, H * 0.5, 0)
	b.add_child(cs)
	root.add_child(b)
	b.global_position = org + feet
	for i in 20: await physics_frame
	var p0 := b.global_position - org
	for i in 100:
		b.velocity = dir * 2.2 + Vector3(0, -2.0, 0)
		b.move_and_slide()
		await physics_frame
	var p1 := b.global_position - org
	var crossed := false
	if dir.x > 0.5: crossed = p1.x > PX0
	elif dir.x < -0.5: crossed = p1.x < PX1
	elif dir.z > 0.5: crossed = p1.z > PZ0
	else: crossed = p1.z < PZ1
	var under: Array = _floor(p1.x, p1.z, p1.y + 0.5)
	print("SWDRIVE %s | start(%.4f, %.4f, %.4f) floor %.4f %s | end(%.4f, %.4f, %.4f) | crossed the face plane %s | under him %.4f %s" % [label, p0.x, p0.y, p0.z, f[0], f[1], p1.x, p1.y, p1.z, str(crossed), under[0], under[1]])
	b.queue_free()
