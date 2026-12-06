extends SceneTree
# Can the player walk through a person? Measures the closest the player gets to a keeper while walking straight at
# him, with the fix on and with it off (AL_NOPEOPLE=1).
# Run: xvfb-run -a -s "-screen 0 480x270x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/peoplesolid.gd
var m

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 4: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 10: await process_frame
	var people := get_nodes_in_group("people")
	print("people_in_group=", people.size())
	var keeper: Node3D = m.mission.keepers["cafe"].node
	print("keeper at ", keeper.global_position, " in_group=", keeper.is_in_group("people"))
	var off := OS.get_environment("AL_NOPEOPLE") == "1"
	var home: Vector3 = keeper.global_position
	m.player.teleport(Vector3(home.x, 0.1, home.z - 1.4))
	for i in 3: await physics_frame
	m.player.yaw = PI                      # forward (-sin yaw, -cos yaw): PI faces +Z, straight at him
	m.player.touch.move = Vector2(0, -1)
	var closest := 99.0
	for i in 45:
		await physics_frame
		var d: Vector3 = m.player.global_position - keeper.global_position; d.y = 0.0
		closest = minf(closest, d.length())
		if i % 6 == 0: print("  f", i, " player_z=", "%.3f" % m.player.global_position.z, " dist=", "%.3f" % d.length(), " keeper_z=", "%.3f" % keeper.global_position.z)
		if i % 5 == 0: print("  f", i, " player_z=", "%.3f" % m.player.global_position.z, " dist=", "%.3f" % d.length(), " keeper_z=", "%.3f" % keeper.global_position.z)
	m.player.touch.move = Vector2.ZERO
	print("FIX=", "off" if off else "on", " closest_approach=", "%.3f" % closest, " m, player_z=", "%.2f" % m.player.global_position.z, " keeper_z=", "%.2f" % keeper.global_position.z)
	quit()
