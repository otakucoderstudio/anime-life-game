extends SceneTree
# Known-answer check for character.gd setup()'s scale argument.
# 1.0 must leave the node tree exactly as it was (no scale assigned at all), 1.12 must reach the
# mesh transforms as exactly 1.12x, and 0.0 must be refused with 1.0 kept.
func _initialize():
	var cfgs := [[1.0, "ren"], [1.12, "ren"], [1.0, "res_shopworker"], [0.0, "ren"]]
	for cfg in cfgs:
		var f: float = cfg[0]
		var which: String = cfg[1]
		var n := Node3D.new()
		n.set_script(load("res://actors/character.gd"))
		root.add_child(n)
		var ok: bool = n.setup(f, which)
		for i in 3: await process_frame
		var hold: Node3D = null
		for c in n.get_children():
			if c is Node3D: hold = c; break
		var top := -1e9
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = mi.global_transform * mi.get_aabb()
			top = maxf(top, ab.end.y)
		print("SCALE cfg=%.2f %s ok=%s hold_scale=%s top=%.4f" % [f, which, str(ok), str(hold.scale if hold != null else "?"), top])
		n.queue_free()
		await process_frame
	quit()
