# HOUSE 1's DOORS AGAINST A HOUSE THAT WORKS. For the first et_house_1 door and the first et_house_4 door: the door
# point, its return spot, the ground under each, and what a ray at knee height finds between them - so the 1.5 m the
# sweep measured can be read as either a bad return spot or a real drop in front of the door.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_h1door.gd
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var seen := {}
	for d in m.doors:
		var kind := String(d.get("kind", ""))
		if kind != "et_house_1_int" and kind != "et_house_4_int": continue
		if seen.has(kind): continue
		seen[kind] = true
		var p := Vector3(float(d.p[0]), 0.0, float(d.p[2]))
		var r := Vector3(float(d.ret[0]), 0.0, float(d.ret[2]))
		var gp: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 6.0, 0), p + Vector3(0, -6.0, 0)))
		var gr: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(r + Vector3(0, 6.0, 0), r + Vector3(0, -6.0, 0)))
		print("H1DOOR %s p(%.2f,%.2f) ret(%.2f,%.2f) dist %.2f | ground at p %.3f at ret %.3f | keys %s" % [
			kind, p.x, p.z, r.x, r.z, Vector2(r.x - p.x, r.z - p.z).length(),
			float(gp.position.y) if not gp.is_empty() else -99.0, float(gr.position.y) if not gr.is_empty() else -99.0, str(d.keys())])
		# the ground along the line between them, every 0.25 m
		var line := ""
		for t: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var q: Vector3 = p.lerp(r, t)
			var g: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 6.0, 0), q + Vector3(0, -6.0, 0)))
			line += " %.2f:%.3f" % [t, float(g.position.y) if not g.is_empty() else -99.0]
		print("H1DOOR %s ground along the line p->ret%s" % [kind, line])
	quit(0)
