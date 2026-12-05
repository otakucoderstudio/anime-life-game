extends SceneTree
# Can the player walk off the edge of the open rail cut and drop to the track bed? The ground slab ends at
# x +-2.9 along the cut, and the sideways probe found no collider on the cut face at any height -5..-0.3.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(20)
	p = m.player
	for z in [50.0, 60.0, 80.0, 100.0, 120.0, 135.0]:
		for s in [-1.0, 1.0]:
			p.teleport(Vector3(s * -5.0, 1.2, z))
			p._h = Vector2(s * 3.0, 0.0)
			var lo := 99.0
			for i in 120:
				p._h = Vector2(s * 3.0, 0.0)
				await physics_frame
				lo = minf(lo, p.global_position.y)
			var pp: Vector3 = p.global_position
			print("CE z=%.0f from x=%.0f walking %s: end x=%.2f y=%.2f z=%.2f lowest=%.2f %s" % [z, s * -5.0, "east" if s > 0.0 else "west", pp.x, pp.y, pp.z, lo, "FELL" if lo < -1.0 else "held"])
	quit()
