# WHAT STOPS A BODY AT z -96.2171? Main's candidate: the apron, a 0.35 m step in the record at z -96.486..-99.086.
# The body's capsule radius is 0.2679, so its leading edge at the stop is -96.4850, and the apron's front face is
# -96.486 - one millimetre apart. This prints what is actually there, then tests a lone 0.35 m step with nothing else.
extends SceneTree
var m: Node
func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	return m.get_world_3d().direct_space_state.intersect_ray(q)
func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	# 1 straight down at the stop point and at the capsule's leading edge
	for z in [-96.2171, -96.4850, -96.6000]:
		var r := _ray(Vector3(269.96, 1.20, z), Vector3(269.96, -1.00, z))
		print("APRON down at z %.4f: hit %s at y %.4f" % [z, str(not r.is_empty()), (r.position as Vector3).y if not r.is_empty() else -99.0])
	# 2 forward at three heights, to find the face that stops a body
	for y in [0.20, 0.35, 0.50]:
		var r := _ray(Vector3(269.96, y, -95.50), Vector3(269.96, y, -98.00))
		print("APRON forward at y %.2f: hit %s at z %.4f" % [y, str(not r.is_empty()), (r.position as Vector3).z if not r.is_empty() else -99.0])
	# 3 a lone 0.35 m step, 300 m from the town, on a floor of its own. The first attempt put it at z -80, which is
	# inside East Town, and the body stopped 1.04 m short of the step on a district prop: a test that calls itself
	# alone and is not alone measures the town.
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(4.0, 0.35, 4.0); cs.shape = bs; sb.add_child(cs)
	root.add_child(sb); sb.global_position = Vector3(271.5, 0.175, 300.0)
	var floor_b := StaticBody3D.new(); var cs2 := CollisionShape3D.new(); var bs2 := BoxShape3D.new()
	bs2.size = Vector3(8.0, 0.20, 12.0); cs2.shape = bs2; floor_b.add_child(cs2)
	root.add_child(floor_b); floor_b.global_position = Vector3(271.5, -0.10, 296.0)
	for i in 8: await physics_frame
	var p := CharacterBody3D.new(); var pc := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
	cap.radius = 0.2679; cap.height = 1.5179; pc.shape = cap; pc.position.y = 1.5179 * 0.5; p.add_child(pc)
	root.add_child(p); p.global_position = Vector3(271.5, 0.10, 295.50)
	for i in 60:
		p.velocity.y -= 9.8 * (1.0 / 60.0); p.move_and_slide(); await physics_frame
	var z0 := p.global_position.z
	for i in 120:
		p.velocity.y -= 9.8 * (1.0 / 60.0); p.velocity.z = 1.6; p.move_and_slide(); await physics_frame
	print("APRON lone step: z %.4f -> %.4f (moved %.4f), y %.4f  on_floor %s  normal %s" % [z0, p.global_position.z, p.global_position.z - z0, p.global_position.y, str(p.is_on_floor()), str(p.get_floor_normal())])
	quit()
