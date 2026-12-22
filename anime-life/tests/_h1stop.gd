# WHERE A HOUSE 1 DOOR STOPS THE BODY, against a house that works. Same approach for both (the door's own ret), and
# every ten frames it prints the body's position and what a knee-height ray finds in front of it - so the refusal is
# named by a collider rather than guessed at.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_h1stop.gd
extends SceneTree
func _try(m, p, kind: String) -> void:
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var d0 := {}
	for d in m.doors:
		if String(d.get("kind", "")) == kind: d0 = d; break
	if d0.is_empty(): print("H1STOP %s: no door record" % kind); return
	var dp := Vector3(float(d0.p[0]), 0.0, float(d0.p[2]))
	var r := Vector3(float(d0.ret[0]), 0.0, float(d0.ret[2]))
	print("H1STOP %s label '%s' p(%.2f,%.2f) ret(%.2f,%.2f)" % [kind, String(d0.get("label", "")), dp.x, dp.z, r.x, r.z])
	p.teleport(r + Vector3(0, 0.10, 0))
	var aim: Vector3 = dp - r
	p.yaw = atan2(-aim.x, -aim.z)
	for i: int in 8: await physics_frame
	Input.action_press("ui_up")
	for i: int in 120:
		await physics_frame
		if m.inside_kind != "":
			print("H1STOP %s ENTERED after %d frames" % [kind, i])
			Input.action_release("ui_up"); m.exit_interior()
			for j: int in 10: await process_frame
			return
		if i % 20 == 0:
			var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.5, 0), p.global_position + Vector3(0, 0.5, 0) + aim.normalized() * 1.2)
			q.exclude = [p.get_rid()]
			var h: Dictionary = sp.intersect_ray(q)
			var what := "nothing"
			if not h.is_empty():
				var c = h.get("collider")
				what = "%s at %.2f m, n %s" % [String(c.name) if c != null else "?", (h.position as Vector3).distance_to(p.global_position), str((h.normal as Vector3).snapped(Vector3(0.01,0.01,0.01)))]
			print("H1STOP %s f%02d at (%.2f,%.3f,%.2f) dist to door %.2f | ahead: %s" % [kind, i, p.global_position.x, p.global_position.y, p.global_position.z, Vector2(p.global_position.x - dp.x, p.global_position.z - dp.z).length(), what])
	Input.action_release("ui_up")
	print("H1STOP %s NOT ENTERED at (%.2f,%.3f,%.2f)" % [kind, p.global_position.x, p.global_position.y, p.global_position.z])
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	for kind: String in ["et_house_4_int", "et_house_1_int"]:
		await _try(m, p, kind)
	quit(0)
