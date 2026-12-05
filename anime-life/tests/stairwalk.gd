extends SceneTree
# Does the way down still work? Walk into the S2 kiosk stair mouth (-9.5..-7.1, 14.5..18.5) from the pavement
# and check he descends onto the platform instead of falling through the opening.
var m
var p
func _w(n: int) -> void:
	for i in n: await physics_frame
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	await _w(20)
	p = m.player
	var runs := [["s2_kiosk", Vector3(-8.3, 1.2, 11.0), Vector2(0, 2.5)], ["s1_kiosk", Vector3(9.7, 1.2, -73.5), Vector2(0, 2.5)]]
	for r in runs:
		p.teleport(r[1])
		var trail: Array = []
		for i in 300:
			p._h = r[2]
			await physics_frame
			if i % 20 == 0: trail.append("%.2f" % p.global_position.y)
		var pp: Vector3 = p.global_position
		print("SW %s end x=%.2f y=%.2f z=%.2f trail=%s %s" % [r[0], pp.x, pp.y, pp.z, ",".join(trail), "FELL" if pp.y < -5.0 else "ok"])
	quit()
