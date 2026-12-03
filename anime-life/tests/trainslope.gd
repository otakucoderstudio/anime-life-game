extends SceneTree
# Slope alignment: on the ramp the cars must pitch with the rail profile; on the flat they must stay level.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var t = m.train
	t.set_process(false); t.set_physics_process(false)
	var worst_flat := 0.0
	var slope_max := 0.0
	for z in [60.0, 66.0, 70.0, 74.0]:
		t.z = z; t._place()
		for i in 4: await process_frame
		var r: float = (t._cars[0] as Node3D).rotation.x
		slope_max = maxf(slope_max, absf(r))
	t.dir = 1.0
	t.z = 10.0; t._place()
	for i in 4: await process_frame
	for c in t._cars: worst_flat = maxf(worst_flat, absf((c as Node3D).rotation.x))
	print("XX slope pitch max %.4f rad (%.2f deg), flat pitch max %.4f rad" % [slope_max, rad_to_deg(slope_max), worst_flat])
	print("XX RESULT ", "PASS" if (slope_max > 0.01 and worst_flat < 0.002) else "FAIL")
	quit()
