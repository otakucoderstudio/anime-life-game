extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ks := {}
	for d in m.doors:
		var k := String(d.get("kind", "?"))
		if not ks.has(k): ks[k] = d
	print("DOORKINDS n=%d" % m.doors.size())
	var names: Array = ks.keys(); names.sort()
	for k in names: print("DOORKIND %-22s %s" % [k, str(ks[k])])
	quit(0)
