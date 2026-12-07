extends SceneTree
# EAST TOWN v2.6 WALK. Fit mesh + the room's own collision (floor slabs at her levels, hole over the stairwell) + the plane
# from her v2.6 row, whose top is now the landing's front edge (z -5.743, slope 37.186). The player's capsule, r 0.3 h 1.7.
# The treads are read from the mesh itself in a separate layer, so burial and floating are distances.
const INT := "res://assets/models/easttown/interiors/et_house_1_int.glb"
const OUT := "/tmp/al/scratch_png/"
const SPEED := 1.2
const R := 0.3
const H := 1.7
var space: PhysicsDirectSpaceState3D
var pl: CharacterBody3D
var w: Node3D

func _initialize():
	w = Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.5, 0.56, 0.64)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 1.0
	env.environment = e; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, -30, 0); sun.light_energy = 1.1; w.add_child(sun)
	var inst: Node3D = (load(INT) as PackedScene).instantiate(); w.add_child(inst)
	await process_frame
	var mb := StaticBody3D.new(); mb.collision_layer = 2; mb.collision_mask = 0; w.add_child(mb)
	for g in inst.find_children("*", "MeshInstance3D", true, false):
		var m := g as MeshInstance3D
		if m.mesh == null: continue
		var cs := CollisionShape3D.new(); cs.shape = m.mesh.create_trimesh_shape(); cs.transform = m.global_transform
		mb.add_child(cs)
	await physics_frame
	space = root.get_world_3d().direct_space_state
	# which mesh is loaded? the fit mesh reads 0.884 at z -2.5, the old one 0.860
	print("WALK mesh check: tread at z -2.50 = %.4f (fit 0.884, old 0.860); top surface at z -5.90 = %.4f (fit 3.380, old 3.260)" % [_tread(Vector3(2.3622, 0.5, -2.5)), _top_at(Vector3(2.3622, 5.0, -5.90))])
	# room collision: ground 0.260, first floor 3.380 with the stairwell hole x 1.93..2.795, z -5.743..-1.63
	_floor(Vector3(0, 0.11, -1.405), Vector3(5.688, 0.3, 9.478))
	var hy := 3.38 - 0.15
	_floor(Vector3((-2.844 + 1.93) / 2.0, hy, -1.405), Vector3(1.93 + 2.844, 0.3, 9.478))
	_floor(Vector3((2.795 + 2.844) / 2.0, hy, -1.405), Vector3(2.844 - 2.795, 0.3, 9.478))
	_floor(Vector3((1.93 + 2.795) / 2.0, hy, (-6.144 + -5.743) / 2.0), Vector3(0.865, 0.3, 0.401))
	_floor(Vector3((1.93 + 2.795) / 2.0, hy, (-1.63 + 3.334) / 2.0), Vector3(0.865, 0.3, 4.964))
	# the plane from her v2.6 row
	var bottom := Vector3(2.36225, 0.26, -1.6304)
	var top := Vector3(2.36225, 3.38, -5.743)
	var dir := (top - bottom).normalized()
	var n := Vector3(0, -dir.z, dir.y).normalized()
	var body := StaticBody3D.new(); var c2 := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(0.8677, 0.2, bottom.distance_to(top)); c2.shape = bs; body.add_child(c2); w.add_child(body)
	body.global_transform = Transform3D(Basis(n.cross(dir), n, dir), (bottom + top) / 2.0 - n * 0.1)
	print("WALK ramp: length %.4f slope %.3f deg, top at the landing front edge z %.4f" % [bottom.distance_to(top), rad_to_deg(atan2(3.12, 4.1126)), top.z])
	# the player's capsule
	pl = CharacterBody3D.new(); var c3 := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = R; cap.height = H; c3.shape = cap; pl.add_child(c3)
	var vis := MeshInstance3D.new(); var cm := CapsuleMesh.new(); cm.radius = R; cm.height = H; vis.mesh = cm
	var vm := StandardMaterial3D.new(); vm.albedo_color = Color(0.85, 0.30, 0.22); vis.material_override = vm; pl.add_child(vis)
	pl.collision_layer = 1; pl.collision_mask = 1; w.add_child(pl)
	# ---- LEG A: up the flight
	pl.global_position = Vector3(2.36225, 0.26 + H / 2.0 + 0.02, -0.60)
	await _settle(25)
	var a := await _walk(Vector3(0, 0, -1), 5.45, "A")
	print("WALK A end: feet %.4f at z %.3f" % [pl.global_position.y - H / 2.0, pl.global_position.z])
	# ---- LEG B: across the landing to its outer edge
	var b := await _walk(Vector3(0, 0, -1), 0.45, "B")
	print("WALK B end: feet %.4f at z %.3f (landing top 3.380, landing outer edge z -6.0563)" % [pl.global_position.y - H / 2.0, pl.global_position.z])
	# ---- LEG C: the stair's outer side. Stand on the landing, walk +x, and see if anything stops the capsule
	pl.global_position = Vector3(2.36225, 3.38 + H / 2.0 + 0.02, -5.90)
	await _settle(25)
	print("WALK C placed on the landing: feet %.4f" % (pl.global_position.y - H / 2.0))
	var c := await _walk(Vector3(1, 0, 0), 1.20, "C")
	print("WALK C end: feet %.4f at x %.3f z %.3f" % [pl.global_position.y - H / 2.0, pl.global_position.x, pl.global_position.z])
	# ---- frames
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 60.0
	pl.visible = false; pl.global_position = Vector3(0, -60, 0)
	cam.global_position = Vector3(2.20, 3.38 + 1.55, -6.55); cam.look_at(Vector3(2.20, 3.05, -2.60), Vector3.UP); cam.current = true
	for i in 14: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OUT + "etwalk26_meshonly.png")
	pl.visible = true
	pl.global_position = Vector3(2.36225, 3.38 + H / 2.0 + 0.02, -5.90)
	await _settle(25)
	cam.global_position = Vector3(0.60, 5.10, -4.30); cam.look_at(Vector3(2.45, 3.60, -5.85), Vector3.UP)
	for i in 14: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OUT + "etwalk26_head.png")
	pl.global_position = Vector3(2.36225, 0.26 + H / 2.0 + 0.02, -3.60)
	await _settle(25)
	cam.global_position = Vector3(6.90, 2.55, -3.30); cam.look_at(Vector3(2.36, 1.75, -3.55), Vector3.UP)
	for i in 14: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OUT + "etwalk26_side.png")
	print("WALK frames saved")
	quit()

func _floor(c: Vector3, s: Vector3) -> void:
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = s; cs.shape = bs; b.add_child(cs); w.add_child(b); b.global_position = c

func _settle(n: int) -> void:
	for i in n:
		pl.velocity = Vector3(0, -2.0, 0); pl.move_and_slide(); await physics_frame

func _ray(from: Vector3, to: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, to); q.collision_mask = 2; q.hit_from_inside = true
	var h := space.intersect_ray(q)
	if h.is_empty(): return NAN
	return float(h.position.y)

func _tread(p: Vector3) -> float: return _ray(p + Vector3(0, 0.45, 0), p + Vector3(0, -1.2, 0))
func _top_at(p: Vector3) -> float: return _ray(p, p + Vector3(0, -4.0, 0))

func _walk(dirv: Vector3, dist: float, tag: String) -> Array:
	var last := pl.global_position; var travelled := 0.0; var i := 0
	var wb := 0.0; var wf := 0.0; var wat := Vector3.ZERO
	while travelled < dist and i < 500:
		pl.velocity.x = dirv.x * SPEED; pl.velocity.z = dirv.z * SPEED
		pl.velocity.y = -0.5 if pl.is_on_floor() else pl.velocity.y - 9.8 / 60.0
		pl.move_and_slide()
		await physics_frame
		i += 1
		travelled += Vector2(pl.global_position.x - last.x, pl.global_position.z - last.z).length()
		last = pl.global_position
		var feet := pl.global_position.y - H / 2.0
		var tr := _tread(pl.global_position)
		if not is_nan(tr) and absf(feet - tr) < 0.35:
			var gap := feet - tr
			if gap < wb: wb = gap; wat = pl.global_position
			if gap > wf: wf = gap; wat = pl.global_position
		if i % 25 == 0 or travelled >= dist:
			print("WALK %s t %.2f z %.3f x %.3f feet %.4f tread %s on_floor %s" % [tag, travelled, pl.global_position.z, pl.global_position.x, feet, ("%.4f" % tr) if not is_nan(tr) else "none", str(pl.is_on_floor())])
	print("WALK %s worst buried %.4f worst floating %.4f" % [tag, wb, wf])
	return []
