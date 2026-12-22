# HOUSE 1 AGAINST HOUSE 4: is there an opening where the door record says the door is, and whose collider is the body
# stopping against. Read-only. For each kind: the door record's own placement, a ray through the doorway at three
# heights, and the collider that ray hits named by instance id, shape index, face index and node path - because a
# class name and a normal do not identify a collider.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_h1shell.gd
extends SceneTree
func _name_of(m, c) -> String:
	if c == null: return "?"
	var n = c as Node
	if n == null: return "?"
	var path := String(n.get_path())
	return "%s [%s]" % [path, n.get_class()]
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for kind: String in ["et_house_4_int", "et_house_1_int"]:
		var d0 := {}
		for d in m.doors:
			if String(d.get("kind", "")) == kind: d0 = d; break
		if d0.is_empty(): print("SHELL %s: no door record" % kind); continue
		var p := Vector3(float(d0.p[0]), 0.0, float(d0.p[2]))
		var r := Vector3(float(d0.ret[0]), 0.0, float(d0.ret[2]))
		var dir: Vector3 = (p - r).normalized()
		print("SHELL %s door (%.3f,%.3f) ret (%.3f,%.3f) org %s yaw %s side %s" % [kind, p.x, p.z, r.x, r.z, str(d0.get("org")), str(d0.get("yaw")), str(d0.get("side"))])
		for h: float in [0.10, 0.60, 1.10, 1.80]:
			var from: Vector3 = r + Vector3(0, h, 0)
			var q := PhysicsRayQueryParameters3D.create(from, from + dir * 3.0)
			var hit: Dictionary = sp.intersect_ray(q)
			if hit.is_empty():
				print("SHELL %s h %.2f: NOTHING within 3 m - an opening" % [kind, h])
			else:
				print("SHELL %s h %.2f: hit at %.2f m from ret, id %d shape %d face %d n %s | %s" % [
					kind, h, (hit.position as Vector3).distance_to(from), int(hit.collider_id), int(hit.shape), int(hit.face_index),
					str((hit.normal as Vector3).snapped(Vector3(0.01,0.01,0.01))), _name_of(m, hit.collider)])
		# and across the doorway, to find its width: a sideways ray at the door plane
		var side := Vector3(-dir.z, 0, dir.x)
		var at: Vector3 = p - dir * 0.30 + Vector3(0, 1.10, 0)
		var qs := PhysicsRayQueryParameters3D.create(at - side * 2.0, at + side * 2.0)
		var hs: Dictionary = sp.intersect_ray(qs)
		if hs.is_empty(): print("SHELL %s across the doorway at 1.10 m: nothing within 2 m either side" % kind)
		else: print("SHELL %s across the doorway at 1.10 m: first hit at %.2f m, id %d | %s" % [kind, (hs.position as Vector3).distance_to(at - side * 2.0) - 2.0, int(hs.collider_id), _name_of(m, hs.collider)])
	quit(0)
