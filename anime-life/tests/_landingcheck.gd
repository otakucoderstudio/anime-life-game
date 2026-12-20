# WHERE EVERY PERSON ENDS UP AFTER THE LANDING CLEAR. For each shop: room-local position, whether that spot is inside any mesh
# in the room, and how far their facing is from pointing at the middle of the room.
extends SceneTree
func _initialize() -> void:
	var kinds := ["cafe", "konbini", "phone"]
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	for kind in kinds:
		var ret := Vector3(0.0, 0.0, 3.0)
		for d in m.doors:
			if String(d.get("kind", "")) == kind and d.has("ret"):
				ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
		await m._enter_fade(kind, ret)
		for i: int in 20: await process_frame
		var room: Node3D = m.interior
		var org: Vector3 = room.global_position
		var boxes: Array = []
		for mi in room.find_children("*", "MeshInstance3D", true, false):
			var mn := String(mi.name)
			if mn.begins_with("Resident") or mn == "ContactShadow": continue
			var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			boxes.append({"n": mn, "ab": ab})
		for p in root.get_tree().get_nodes_in_group("people"):
			var n := p as Node3D
			if n == null or not room.is_ancestor_of(n): continue
			var loc: Vector3 = n.global_position - org
			var inside := "-"
			for b in boxes:
				if (b["ab"] as AABB).has_point(n.global_position + Vector3(0, 0.9, 0)): inside = String(b["n"]); break
			var fwd: Vector3 = -n.global_transform.basis.z
			var to_mid: Vector3 = (Vector3(org.x, n.global_position.y, org.z) - n.global_position)
			to_mid.y = 0.0
			var dot := fwd.normalized().dot(to_mid.normalized()) if to_mid.length() > 0.05 else 0.0
			print("LC %-8s person=%-26s local=(%.2f, %.2f) inside=%s facing_mid=%.2f" % [kind, String(n.name), loc.x, loc.z, inside, dot])
	quit(0)
