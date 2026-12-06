extends SceneTree
# Every character the game spawns, with the walk/run speed it ends up using, so a change to the fallback table
# can be shown not to move any body that declares its own speed.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 40: await process_frame
	var n := 0
	for c in m.find_children("*", "Node3D", true, false):
		if not ("clip_authored" in c): continue
		var ca: Dictionary = c.clip_authored
		if ca.is_empty(): continue
		n += 1
		print("AW %s walk=%.4f run=%.4f" % [c.name, float(ca["walk"]["speed"]), float(ca["run"]["speed"])])
	print("AW characters=%d" % n)
	quit()
