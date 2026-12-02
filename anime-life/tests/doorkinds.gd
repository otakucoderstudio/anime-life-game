extends SceneTree
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await physics_frame
	var c := {}
	for d in m.doors: c[String(d.kind)] = int(c.get(String(d.kind), 0)) + 1
	print("KINDS ", c)
	print("SPECS ", m.interior_specs.keys())
	quit()
