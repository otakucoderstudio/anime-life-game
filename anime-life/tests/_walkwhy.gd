# WHY DOES A BODY AT THE DOORWAY NOT MOVE? Same body, three places: the street outside, the doorway, the room.
# The instrument prints its own state every frame it is asked about: velocity before and after move_and_slide,
# is_on_floor, floor_normal, safe_margin, up_direction. A body that does not move is not "standing".
extends SceneTree
var m: Node
func _make(rad: float, h: float) -> CharacterBody3D:
	# THE CAPSULE SITS WHERE THE GAME PUTS IT: player/player.gd:187 sets cs.position.y = 0.85 * K, so the body's
	# origin is at the feet and the capsule's centre is 0.85*K above it. Centring the capsule on the origin (what the
	# first version of this probe did) makes every landed y read 0.85 too high and reports the head 0.85 too high too.
	var p := CharacterBody3D.new(); var c := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = rad; cap.height = h; c.shape = cap; c.position.y = h * 0.5; p.add_child(c)
	root.add_child(p)
	return p
func _run(tag: String, rad: float, h: float, at: Vector3, dz: float) -> void:
	var p := _make(rad, h)
	p.global_position = at
	for i in 90:
		p.velocity.y -= 9.8 * (1.0 / 60.0)
		p.move_and_slide()
		await physics_frame
	var landed := p.global_position
	print("WALKWHY %s r %.3f h %.3f landed y %.4f at z %.4f  on_floor %s  normal %s  safe_margin %.4f  up %s" % [
		tag, rad, h, landed.y, landed.z, str(p.is_on_floor()), str(p.get_floor_normal()), p.safe_margin, str(p.up_direction)])
	for i in 4:
		var before := p.velocity
		p.velocity.z = dz
		p.move_and_slide()
		print("WALKWHY %s frame %d vel before %s  after %s  pos %s  on_floor %s" % [tag, i, str(before), str(p.velocity), str(p.global_position), str(p.is_on_floor())])
		await physics_frame
	for i in 90:
		p.velocity.y -= 9.8 * (1.0 / 60.0)
		p.velocity.z = dz
		p.move_and_slide()
		await physics_frame
	print("WALKWHY %s after 90 frames of z %.2f: z %.4f -> %.4f (moved %.4f), y %.4f" % [tag, dz, landed.z, p.global_position.z, p.global_position.z - landed.z, p.global_position.y])
	p.queue_free()
func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	# the game's own capsule is radius 0.3, height 1.7 (player/player.gd:186)
	# THE GAME'S OWN PLAYER IS 1.5179 TALL, NOT 1.7000. K = 1/WORLD_SCALE and the capsule is 0.3*K and 1.7*K; the
	# 1.7000 figure is the unscaled one and testing it measured a body the game never builds.
	await _run("street-real", 0.2679, 1.5179, Vector3(269.96, 1.60, -96.00), -1.6)
	await _run("doorway-real", 0.2679, 1.5179, Vector3(269.96, 1.60, -99.60), -1.6)
	await _run("room-real", 0.2679, 1.5179, Vector3(269.96, 1.60, -102.00), -1.6)
	await _run("doorway-unscaled", 0.30, 1.70, Vector3(269.96, 1.60, -99.60), -1.6)
	quit()
