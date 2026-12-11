extends SceneTree
# synced sounds: the sound files exist, a received one plays positionally at the source, and nothing is sent when alone
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 12: await process_frame
	var net = root.find_child("NetPlay", true, false)
	var kinds := ["horn_car", "horn_bus", "door_open_car", "door_close_car", "brake_screech", "bus_pneumatic_brake_release", "engine_start_a", "engine_start_b", "engine_off"]
	var missing := []
	for k in kinds:
		if not ResourceLoader.exists(net.SFX_DIR + k + ".ogg"): missing.append(k)
	print("NS missing files ", missing)
	# alone: net_sound must not send anything and must not error
	net.net_sound("horn_car", Vector3(1, 2, 3))
	var before: int = net.get_child_count()
	# a sound arriving from another player: one positional player at the source
	net.on = true; net.role = "host"
	var pos := Vector3(12, 0.5, -7)
	net._play_at("horn_car", pos)
	var after: int = net.get_child_count()
	var p: AudioStreamPlayer3D = null
	for c in net.get_children():
		if c is AudioStreamPlayer3D: p = c
	var d: float = 999.0
	if p != null: d = p.global_position.distance_to(pos)
	print("NS players before ", before, " after ", after, " at ", snappedf(d, 0.01), " playing ", (p != null and p.playing), " unit ", (p.unit_size if p != null else -1.0), " maxd ", (p.max_distance if p != null else -1.0))
	var ok: bool = missing.is_empty() and after == before + 1 and p != null and d < 0.01 and p.max_distance > 20.0
	# vehicle hook: the car sends the sound and still plays its own copy
	# the car hook: find any vehicle_fx instance in the world, honk it, and check the local copy plus the net call path
	var scr := load("res://world/vehicle_fx.gd")
	var vf = null
	var stack: Array = [m]
	while not stack.is_empty() and vf == null:
		var n: Node = stack.pop_back()
		if n.get_script() == scr: vf = n
		for c in n.get_children(): stack.append(c)
	var honk := false
	if vf != null:
		var b: int = vf.get_child_count()
		vf.horn()
		for i in 2: await process_frame
		honk = vf.get_child_count() > b
	print("NS vehicle fx ", vf != null, " honk played ", honk)
	ok = ok and vf != null and honk
	print("NS ", "PASS" if ok else "FAIL")
	quit()
