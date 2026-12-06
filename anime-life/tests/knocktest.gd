extends SceneTree
# Does the knock wiring fire when it should and stay quiet when it should not?
# 1. A walking player (4.46 m/s) next to a resident must NOT knock them over.
# 2. A sprinting player (8 m/s) at the same distance must.
# 3. The car footprint test must fire inside the bodywork and not outside it.
# 4. How close a traffic car actually gets to a walking pedestrian, which decides whether the vehicle half can ever fire.
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/knocktest.gd
var m
var peds_node

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	root.get_node("Quality").perf_overlay = false
	for i in 40: await physics_frame
	peds_node = m.get_node_or_null("Pedestrians")
	if peds_node == null:
		print("NO PEDESTRIANS"); quit(); return
	print("peds=", peds_node.peds.size())
	if peds_node.peds.size() < 2:
		print("TOO FEW PEDS"); quit(); return
	var p: Dictionary = peds_node.peds[0]
	var ch: Node3D = p.node
	var rd = p.get("rd")
	print("ragdoll attached=", rd != null, " bodies=", rd.body_count() if rd != null else -1)
	if rd == null: quit(); return
	var pl = m.player
	# 1. a walking player, right next to them
	pl.global_position = ch.global_position + Vector3(0.4, 0.0, 0.0)
	pl.set("_h", Vector2(4.46, 0.0))
	var knocked_walk: bool = peds_node._knock_tick(p, ch, 0.016)
	print("walk 4.46 m/s -> knocked=", knocked_walk, " down=", rd.is_down())
	# 2. a sprinting player at the same distance
	pl.global_position = ch.global_position + Vector3(0.4, 0.0, 0.0)
	pl.set("_h", Vector2(8.0, 0.0))
	var knocked_sprint: bool = peds_node._knock_tick(p, ch, 0.016)
	print("sprint 8.0 m/s -> knocked=", knocked_sprint, " running=", rd.running)
	var hip0 := _hips_y(ch)
	for i in 70: await physics_frame
	var hip1 := _hips_y(ch)
	print("after 70 frames: running=", rd.running, " down=", rd.is_down(), " hips ", "%.3f" % hip0, " -> ", "%.3f" % hip1)
	var again: bool = peds_node._knock_tick(p, ch, 0.016)
	print("tick again while down -> returns ", again)
	# 3. the car footprint test, on the second resident
	var p2: Dictionary = peds_node.peds[1]
	var ch2: Node3D = p2.node
	var rd2 = p2.get("rd")
	var car = m.get("car")
	car.global_position = ch2.global_position + Vector3(0.0, 0.0, 1.2)
	print("car inside footprint -> ", peds_node._car_reaches(car, "car_hatch", ch2.global_position, 5.0, rd2))
	car.global_position = ch2.global_position + Vector3(0.0, 0.0, 2.6)
	print("car 2.6 m ahead (past the 2.03 half length + 0.40 pad) -> ", peds_node._car_reaches(car, "car_hatch", ch2.global_position, 5.0, rd2))
	# 4. how close the traffic cars actually come to a walking resident
	var tr = m.get("traffic")
	var best := 999.0
	if tr != null:
		for i in 90:
			await physics_frame
			for c in tr.cars:
				var n = c.get("n")
				if not (n is Node3D): continue
				for q in peds_node.peds:
					var dd: float = (n as Node3D).global_position.distance_to((q.node as Node3D).global_position)
					best = minf(best, dd)
		print("closest a traffic car came to a resident over 90 frames: ", "%.1f" % best, " m")
	quit()

func _hips_y(ch: Node3D) -> float:
	for pb in ch.find_children("*", "PhysicalBone3D", true, false):
		if String(pb.bone_name).ends_with("Hips"): return (pb as Node3D).global_position.y
	return -99.0
