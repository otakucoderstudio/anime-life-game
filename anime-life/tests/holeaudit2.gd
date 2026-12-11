extends SceneTree
# Every room's front wall, built straight from the spec (no fade, no snapshot): did the finder see an opening, and did it see
# the door itself? The fast version of holeaudit.gd, so all of them fit in one run.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	var kinds: Array = m.interior_specs.keys(); kinds.sort()
	var missing: Array = []
	var blind: Array = []
	for kind in kinds:
		var spec: Dictionary = m.interior_specs[kind]
		var ins = load("res://world/interior.gd").new()
		root.add_child(ins)
		ins.build(kind, spec, {})
		var dx := float(spec.get("door_x", 0.0))
		var holes: Array = ins._holes
		var near := false
		var widths: Array = []
		for h in holes:
			var c: float = (float(h[0]) + float(h[1])) * 0.5
			widths.append(snappedf(float(h[1]) - float(h[0]), 0.01))
			if absf(c - dx) < 1.0: near = true
		var line := "%s holes=%d widths=%s door_x=%.2f" % [kind, holes.size(), str(widths), dx]
		if holes.is_empty(): missing.append(kind); line += "  NO OPENING FOUND"
		elif not near: blind.append(kind); line += "  NO OPENING AT THE DOOR"
		print("AUDIT ", line)
		ins.queue_free()
	print("TOTAL ", kinds.size())
	print("MISSING ", missing)
	print("DOORBLIND ", blind)
	quit()
