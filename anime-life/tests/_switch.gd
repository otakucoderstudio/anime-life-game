# DOES EVERY ROOM HAVE A SWITCH, AND WHAT DOES IT DO? Enters each room kind, reports whether a switch plate exists, how many
# lamps the room has, and their energy before and after the switch is used.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 80: await process_frame
	var kinds: Array = []
	for k in m.interior_specs.keys(): kinds.append(String(k))
	kinds.sort()
	var with_switch := 0
	for k in kinds:
		m.enter(k, Vector3(9.6, 0.1, -4.0))
		for i: int in 4: await process_frame
		var room = m.interior
		if room == null: continue
		var has: bool = room.switch_node != null
		if has: with_switch += 1
		var e0 := 0.0
		for e in room.room_lights:
			var l := e[0] as OmniLight3D
			if l != null and is_instance_valid(l): e0 += l.light_energy
		room.set_lights_on(false)
		var e1 := 0.0
		for e in room.room_lights:
			var l := e[0] as OmniLight3D
			if l != null and is_instance_valid(l): e1 += l.light_energy
		room.set_lights_on(true)
		print("SWITCH %-22s plate=%s lamps=%d energy %.2f -> %.2f" % [k, str(has), room.room_lights.size(), e0, e1])
		m.exit_interior()
		for i: int in 2: await process_frame
	print("SWITCH rooms=%d with_switch=%d" % [kinds.size(), with_switch])
	quit(0)
