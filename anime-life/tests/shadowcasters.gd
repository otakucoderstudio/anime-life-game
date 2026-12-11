extends SceneTree
# How many shadow casters each shadow distance keeps, at three spots. The phone cannot be timed from here (this box
# renders in software), so the atlas is measured in texels (exact) and the distance in casters inside it.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var Q = root.get_node("Quality"); Q.manual = true; Q.set_tier(2)
	var spots := [["spawn", Vector3(0, 0.1, 0)], ["alley_x", Vector3(-35, 0.1, 56)], ["alley_z", Vector3(-45, 0.1, 100)]]
	print("SC texels 2048=", 2048 * 2048, " 1024=", 1024 * 1024)
	for s in spots:
		m.player.teleport(s[1])
		for i in 8: await process_frame
		var p: Vector3 = m.player.global_position
		var n40 := 0; var n30 := 0; var n25 := 0
		for gi in m.find_children("*", "GeometryInstance3D", true, false):
			if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
			if not gi.is_visible_in_tree(): continue
			var d: float = gi.global_position.distance_to(p)
			if d <= 25.0: n25 += 1
			if d <= 30.0: n30 += 1
			if d <= 40.0: n40 += 1
		print("SC %-8s casters<=25m=%d <=30m=%d <=40m=%d" % [String(s[0]), n25, n30, n40])
	quit()
