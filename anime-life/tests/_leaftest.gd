# THE LEAF'S BODY AT A REAL DOOR. The shut pose tests itself: a body walking at a shut leaf never gets inside 3.2 m,
# so lo[i] never rises. Prints the player's distance to the leaf, the slide value, whether the body's shape is enabled,
# and whether the player got past the leaf plane - then does it again with the slide held open from here.
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 --disable-render-loop -s tests/_leaftest.gd
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	var p = m.player
	var ff = m.get_node_or_null("FarField")
	if ff == null: print("LEAF no FarField"); quit(1); return
	# the leaf nearest a known East Town door
	var d0 := {}
	for d in m.doors:
		if String(d.get("kind", "")) == "et_house_4_int": d0 = d; break
	var dp := Vector3(float(d0.p[0]), 0.0, float(d0.p[2]))
	var r := Vector3(float(d0.ret[0]), 0.0, float(d0.ret[2]))
	var best := {}; var bd := 1e9
	for rec in ff.et_leaf:
		var lb: Array = rec[1]
		for i in lb.size():
			var b: Transform3D = lb[i]
			var dd: float = Vector2(b.origin.x - dp.x, b.origin.z - dp.z).length()
			if dd < bd: bd = dd; best = {"rec": rec, "i": i, "b": b}
	print("LEAF door (%.2f,%.2f) nearest leaf at (%.2f,%.3f,%.2f) %.2f m away" % [dp.x, dp.z, best.b.origin.x, best.b.origin.y, best.b.origin.z, bd])
	var outward: Vector3 = (r - dp).normalized()
	var start: Vector3 = dp + outward * 4.5
	var aim: Vector3 = dp - start
	# PASS 1: walk at it and see whether the body is stopped before the leaf opens
	for pass_i: int in 2:
		p.teleport(start + Vector3(0, 0.10, 0))
		p.yaw = atan2(-aim.x, -aim.z)
		for i: int in 8: await physics_frame
		var ops: Array = best.rec[2]
		Input.action_press("ui_up")
		var closest := 1e9
		var lo_max := 0.0
		for i: int in 100:
			await physics_frame
			if pass_i == 1: ops[best.i] = 1.0   # pass 2 holds it open from here
			var d3: float = p.global_position.distance_to(best.b.origin)
			closest = minf(closest, d3)
			lo_max = maxf(lo_max, float(ops[best.i]))
			if i % 25 == 0:
				var body_state := "?"
				var bb = ff.get("_leaf_bodies")
				if bb != null and bb.size() > 0:
					body_state = "disabled" if (bb[0].cs as CollisionShape3D).disabled else "SOLID"
				print("LEAF pass%d f%02d player (%.2f,%.3f,%.2f) dist to leaf %.2f lo %.2f body %s" % [pass_i, i, p.global_position.x, p.global_position.y, p.global_position.z, d3, float(ops[best.i]), body_state])
		Input.action_release("ui_up")
		var past: float = (p.global_position - dp).dot(-outward)
		print("LEAF pass%d END: closest %.2f m, lo reached %.2f, %s" % [pass_i, closest, lo_max, "GOT PAST the door plane" if past > 0.3 else "STOPPED short"])
		for i: int in 20: await physics_frame
	quit(0)
