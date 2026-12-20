# THE SWITCH AS THE PLAYER MEETS IT. Stand at the plate in a house, read the touch button, tap it the way the touch layer
# taps, read the button again, tap back.
extends SceneTree
func _label(m) -> String:
	return "%s visible=%s" % [String(m.player.touch.obtn.text), str(m.player.touch.obtn.visible)]
func _stand(m, room, local: Vector3) -> void:
	m.player.global_position = room.global_transform * local
	m.player.velocity = Vector3.ZERO
func _initialize() -> void:
	var k := OS.get_environment("AL_ROOM")
	if k == "": k = "home"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ret := Vector3(9.6, 0.1, -4.0)
	for d in m.doors:
		if String(d.get("kind", "")) == k and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade(k, ret)
	for i: int in 12: await process_frame
	var room = m.interior
	if room == null or room.switch_node == null: print("SWPROMPT %s no switch" % k); quit(1); return
	var at: Vector3 = room.switch_pos + Vector3(0, -1.35, 0.55)
	for i: int in 14:
		_stand(m, room, Vector3(at.x, 0.1, at.z))
		await process_frame
	print("SWPROMPT %s switch at %s, label=%s" % [k, str(room.switch_pos), _label(m)])
	m.player.touch._open = true
	for i: int in 8:
		_stand(m, room, Vector3(at.x, 0.1, at.z))
		await process_frame
	print("SWPROMPT after tap: switch_on=%s lamps=%.2f label=%s" % [str(room.switch_on), (room.room_lights[0][0] as OmniLight3D).light_energy, _label(m)])
	m.player.touch._open = true
	for i: int in 8:
		_stand(m, room, Vector3(at.x, 0.1, at.z))
		await process_frame
	print("SWPROMPT second tap: switch_on=%s lamps=%.2f label=%s" % [str(room.switch_on), (room.room_lights[0][0] as OmniLight3D).light_energy, _label(m)])
	# and standing in the middle of the room offers nothing
	_stand(m, room, Vector3(0, 0.1, 0))
	for i: int in 10: await process_frame
	print("SWPROMPT away from the plate: label=%s" % _label(m))
	quit(0)
