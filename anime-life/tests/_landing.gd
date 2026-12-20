# THE PLAYER LANDS ON CLEAR FLOOR. A resident is put in the konbini the way the street puts one there, then the player walks in,
# and the distance from the player to every person in the room is measured before and after.
extends SceneTree
func _nearest(m, it: Node3D, at: Vector3) -> String:
	var best := 1e9; var who := "-"
	for p in m.get_tree().get_nodes_in_group("people"):
		var n := p as Node3D
		if n == null or not it.is_ancestor_of(n): continue
		var d: Vector3 = n.global_position - at
		d.y = 0.0
		if d.length() < best: best = d.length(); who = String(n.name)
	return "%s %.2f m" % [who, best]
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var dr: Dictionary = {}
	for d in m.doors:
		if String(d.get("kind", "")) == "konbini": dr = d; break
	var at := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	# a resident walks in first, exactly as the street does it
	await m.resident_enter("konbini", "res_shopworker", at)
	for i: int in 30: await process_frame
	var it: Node3D = m.resident_rooms.get("konbini", null)
	print("LANDING resident room=%s spawn=%s" % [str(it != null), str(it.spawn_point() - it.global_position) if it != null else "-"])
	var ret := Vector3(float(dr.ret[0]), float(dr.ret[1]), float(dr.ret[2])) if dr.has("ret") else at
	await m._enter_fade("konbini", ret)
	for i: int in 20: await process_frame
	var room: Node3D = m.interior
	print("LANDING after entry: player local=%s nearest=%s" % [str(m.player.global_position - room.global_position), _nearest(m, room, m.player.global_position)])
	quit(0)
