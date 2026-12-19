# THE WINDOW PROMPT, AS THE PLAYER MEETS IT. Stand at a window in the cafe, read the button, tap it the way the touch
# layer taps it, read the button again. Then stand at the door and check the door still wins.
extends SceneTree
func _label(m) -> String:
	var t = m.player.touch
	return "%s visible=%s" % [String(t.obtn.text), str(t.obtn.visible)]
func _stand(m, local: Vector3) -> void:
	m.player.global_position = m.interior.global_position + local
	m.player.velocity = Vector3.ZERO
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 120: await process_frame
	m.enter("cafe", Vector3(9.6, 0.0, -4.0))
	for i: int in 30: await process_frame
	var room = m.interior
	var win: Array = []
	for h in room._holes:
		if absf((float(h[0]) + float(h[1])) * 0.5 - float(room.door_x)) > 1.0: win = h; break
	print("WPROMPT holes=%d window=[%.2f..%.2f] top=%.2f z=%.2f door_x=%.2f" % [room._holes.size(), float(win[0]), float(win[1]), float(win[2]), float(win[3]), room.door_x])
	var wx: float = (float(win[0]) + float(win[1])) * 0.5
	_stand(m, Vector3(wx, 0.1, float(win[3]) + 0.9))
	for i: int in 12: await process_frame
	_stand(m, Vector3(wx, 0.1, float(win[3]) + 0.9))
	for i: int in 4: await process_frame
	print("WPROMPT at window, shut=%s label=%s" % [str(room.windows_shut), _label(m)])
	m.player.touch._open = true
	for i: int in 6: await process_frame
	_stand(m, Vector3(wx, 0.1, float(win[3]) + 0.9))
	for i: int in 4: await process_frame
	print("WPROMPT after tap, shut=%s label=%s shaded=%s" % [str(room.windows_shut), _label(m), str(room.room_shaded)])
	m.player.touch._open = true
	for i: int in 6: await process_frame
	_stand(m, Vector3(wx, 0.1, float(win[3]) + 0.9))
	for i: int in 4: await process_frame
	print("WPROMPT second tap, shut=%s label=%s shaded=%s" % [str(room.windows_shut), _label(m), str(room.room_shaded)])
	# the door still wins where the door is
	_stand(m, Vector3(room.door_x, 0.1, float(room._front_z) + 0.8))
	for i: int in 10: await process_frame
	_stand(m, Vector3(room.door_x, 0.1, float(room._front_z) + 0.8))
	for i: int in 4: await process_frame
	print("WPROMPT at door, label=%s" % _label(m))
	quit(0)
